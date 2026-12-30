#!/usr/bin/env python3
"""COSLINK-Flutter 本地热更新代码服务器（配合 APKSim debug 包 + flutter attach）。

工作流：
1. 启动单实例 APKSim（--window front --adb emulator <app-debug.apk>）；
2. 从 APKSim 日志中自动捕获 Flutter Dart VM Service URL（http://127.0.0.1:<port>/<token>/）；
3. 自动拉起 `flutter attach --debug-url=<url>` 连接到正在运行的 APKSim Flutter VM；
4. 持续监听 lib/ 与 pubspec.yaml 改动，通过本地 HTTP 接口（默认 http://127.0.0.1:8090）通知 App：
   - GET  /status -> 返回当前版本号、是否待更新、改动文件列表、通道连接状态
   - POST /reload -> 触发真正的 Flutter Hot Reload（或 mode=restart 触发 Hot Restart），
                     把新 Dart 代码直接推入正在运行的 APKSim，无需重新编译 APK 或重启模拟器。
"""

from __future__ import annotations

import argparse
import hashlib
import http.server
import json
import os
import re
import signal
import subprocess
import sys
import threading
import time
from pathlib import Path
from typing import Dict, List, Optional, Tuple

PROJECT_DIR = Path(__file__).resolve().parent.parent
DEFAULT_FLUTTER = "/Volumes/Samsung/vibetools/flutter/bin/flutter"
DEFAULT_APK = "/Volumes/Samsung/vibetools/apksim-mcp/apps/COSLINK-Flutter-debug-hot.apk"
VM_SERVICE_RE = re.compile(r"(https?://(?:127\.0\.0\.1|localhost):\d+/[^\s\"']*)", re.IGNORECASE)
ADB_EMULATOR_RE = re.compile(r"\b(emulator-\d+)\b")


def scan_sources(project_dir: Path) -> Tuple[str, Dict[str, Tuple[int, int]]]:
    """扫描 lib/ 下所有 .dart 文件与 pubspec.yaml，返回整体版本哈希与逐文件签名。"""
    files: Dict[str, Tuple[int, int]] = {}
    lib_dir = project_dir / "lib"
    if lib_dir.exists():
        for path in sorted(lib_dir.rglob("*.dart")):
            try:
                st = path.stat()
            except OSError:
                continue
            rel = path.relative_to(project_dir).as_posix()
            files[rel] = (st.st_mtime_ns, st.st_size)
    pubspec = project_dir / "pubspec.yaml"
    if pubspec.exists():
        try:
            st = pubspec.stat()
            files["pubspec.yaml"] = (st.st_mtime_ns, st.st_size)
        except OSError:
            pass
    digest = hashlib.sha1()
    for rel, (mtime_ns, size) in files.items():
        digest.update(f"{rel}:{mtime_ns}:{size}\n".encode("utf-8"))
    return digest.hexdigest()[:12], files


class HotUpdateController:
    def __init__(
        self,
        project_dir: Path,
        flutter_bin: str,
        apk_path: str,
        api_base: str,
        hot_update_url: str,
        launch_apksim: bool = True,
        auto_watch: bool = False,
        debug_url: Optional[str] = None,
        device_id: Optional[str] = None,
    ) -> None:
        self.project_dir = project_dir
        self.flutter_bin = flutter_bin
        self.apk_path = apk_path
        self.api_base = api_base
        self.hot_update_url = hot_update_url
        self.launch_apksim = launch_apksim
        self.auto_watch = auto_watch

        self._lock = threading.RLock()
        self._reload_done = threading.Event()
        self._stop = threading.Event()

        ver, snap = scan_sources(project_dir)
        self.current_version: str = ver
        self.applied_version: str = ver
        self._applied_snapshot: Dict[str, Tuple[int, int]] = snap
        self.changed_files: List[str] = []
        self.update_summary: Optional[str] = None
        self.recommended_mode: str = "reload"

        self.vm_service_url: Optional[str] = debug_url
        self.adb_device: Optional[str] = device_id
        self.attached: bool = False
        self.reloading: bool = False
        self.last_reload_ms: Optional[int] = None
        self.last_error: Optional[str] = None
        self._reload_result_ok: bool = False
        self._reload_result_error: Optional[str] = None

        self._apksim_proc: Optional[subprocess.Popen[str]] = None
        self._attach_proc: Optional[subprocess.Popen[str]] = None
        self._attach_started: bool = False
        self._pid_file = Path(f"/tmp/coslink-flutter-attach-{os.getpid()}.pid")

    def start(self) -> None:
        if self.auto_watch:
            threading.Thread(target=self._watch_loop, daemon=True).start()
        if self.launch_apksim:
            self._start_apksim()
        elif self.vm_service_url:
            self._start_attach(self.vm_service_url, self.adb_device)

    def stop(self) -> None:
        self._stop.set()
        for proc in (self._attach_proc, self._apksim_proc):
            if proc is not None and proc.poll() is None:
                try:
                    proc.terminate()
                    proc.wait(timeout=3)
                except Exception:
                    try:
                        proc.kill()
                    except Exception:
                        pass
        try:
            self._pid_file.unlink(missing_ok=True)
        except OSError:
            pass

    def _flutter_env(self) -> Dict[str, str]:
        env = os.environ.copy()
        env.setdefault("JAVA_HOME", "/opt/homebrew/opt/openjdk@21")
        env.setdefault("ANDROID_HOME", str(Path.home() / "Library/Android/sdk"))
        env["FLUTTER_STORAGE_BASE_URL"] = "https://storage.flutter-io.cn"
        env["PUB_HOSTED_URL"] = "https://pub.flutter-io.cn"
        return env

    def _start_apksim(self) -> None:
        existing = subprocess.run(
            ["pgrep", "-fl", "dev.apksim.Main"],
            capture_output=True,
            text=True,
        )
        if existing.returncode == 0 and existing.stdout.strip():
            raise RuntimeError(
                f"已有 APKSim 实例在运行，请先关闭后再启动热更新服务:\n{existing.stdout.strip()}"
            )
        cmd = [
            "apksim",
            "--window",
            "front",
            "--adb",
            "emulator",
            self.apk_path,
        ]
        print(f"[hot-update] 启动 APKSim: {' '.join(cmd)}", flush=True)
        self._apksim_proc = subprocess.Popen(
            cmd,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            bufsize=1,
        )
        threading.Thread(target=self._read_apksim_logs, daemon=True).start()

    def _read_apksim_logs(self) -> None:
        proc = self._apksim_proc
        if proc is None or proc.stdout is None:
            return
        for raw in proc.stdout:
            line = raw.rstrip("\r\n")
            if not line:
                continue
            print(f"[apksim] {line}", flush=True)
            if "emulator-" in line:
                m_dev = ADB_EMULATOR_RE.search(line)
                if m_dev:
                    with self._lock:
                        self.adb_device = m_dev.group(1)
            if "vm service" in line.lower() or "observatory" in line.lower():
                m_url = VM_SERVICE_RE.search(line)
                if m_url:
                    url = m_url.group(1)
                    with self._lock:
                        self.vm_service_url = url
                        dev = self.adb_device
                        should_attach = not self._attach_started
                        if should_attach:
                            self._attach_started = True
                    if should_attach:
                        self._start_attach(url, dev)

    def _discover_adb_device(self) -> Optional[str]:
        try:
            out = subprocess.run(
                ["adb", "devices"],
                capture_output=True,
                text=True,
                timeout=3,
            ).stdout
            devices = []
            for line in out.splitlines()[1:]:
                parts = line.split()
                if len(parts) >= 2 and parts[1] == "device":
                    devices.append(parts[0])
            for d in devices:
                if d.startswith("emulator-"):
                    return d
            return devices[0] if devices else None
        except Exception:
            pass
        return None

    def _start_attach(self, debug_url: str, device_id: Optional[str]) -> None:
        def _runner() -> None:
            dev = device_id or self._discover_adb_device()
            if not dev:
                time.sleep(1.0)
                dev = self._discover_adb_device()
            cmd = [
                self.flutter_bin,
                "--no-version-check",
                "attach",
                "--debug-url",
                debug_url,
                "--pid-file",
                str(self._pid_file),
                f"--dart-define=COSLINK_API_BASE={self.api_base}",
                "--dart-define=COSLINK_DEBUG_SAMPLES=true",
                f"--dart-define=COSLINK_HOT_UPDATE_URL={self.hot_update_url}",
            ]
            if dev:
                cmd.extend(["-d", dev])
            print(f"[hot-update] 启动 flutter attach: {' '.join(cmd)}", flush=True)
            self._attach_proc = subprocess.Popen(
                cmd,
                cwd=str(self.project_dir),
                env=self._flutter_env(),
                stdin=subprocess.PIPE,
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
                text=True,
                bufsize=1,
            )
            assert self._attach_proc.stdout is not None
            for raw in self._attach_proc.stdout:
                line = raw.rstrip("\r\n")
                if not line:
                    continue
                print(f"[flutter-attach] {line}", flush=True)
                low = line.lower()
                if (
                    "flutter run key commands" in low
                    or "to hot reload changes" in low
                    or "connected to" in low
                ):
                    with self._lock:
                        if not self.attached:
                            self.attached = True
                            self.last_error = None
                            ver, snap = scan_sources(self.project_dir)
                            self.current_version = ver
                            self.applied_version = ver
                            self._applied_snapshot = snap
                            self.changed_files = []
                            print("[hot-update] 热更新通道已就绪！（手动推送模式：全部改完后调用 POST /publish 统一通知 App 更新）", flush=True)
                elif "reloaded" in low or "restarted application" in low:
                    with self._lock:
                        self._reload_result_ok = True
                        self._reload_result_error = None
                    self._reload_done.set()
                elif (
                    "reload rejected" in low
                    or "compilation failed" in low
                    or "error:" in low
                    and self.reloading
                ):
                    with self._lock:
                        self._reload_result_ok = False
                        self._reload_result_error = line[:160]
                    self._reload_done.set()
            with self._lock:
                self.attached = False

        threading.Thread(target=_runner, daemon=True).start()

    def _watch_loop(self) -> None:
        while not self._stop.wait(0.8):
            ver, snap = scan_sources(self.project_dir)
            with self._lock:
                if ver != self.current_version:
                    self.current_version = ver
                    changed = [
                        rel
                        for rel, sig in snap.items()
                        if self._applied_snapshot.get(rel) != sig
                    ]
                    removed = [
                        rel for rel in self._applied_snapshot if rel not in snap
                    ]
                    self.changed_files = sorted(set(changed + removed))

    def status_dict(self) -> Dict[str, object]:
        with self._lock:
            return {
                "version": self.current_version,
                "applied_version": self.applied_version,
                "has_update": self.current_version != self.applied_version,
                "attached": self.attached,
                "reloading": self.reloading,
                "changed_files": list(self.changed_files),
                "summary": self.update_summary,
                "recommended_mode": self.recommended_mode,
                "vm_service_url": self.vm_service_url,
                "last_reload_ms": self.last_reload_ms,
                "error": self.last_error,
            }

    def publish_update(
        self,
        summary: Optional[str] = None,
        mode: str = "reload",
    ) -> Dict[str, object]:
        """全部改动完成并通过测试后统一发布一次热更新通知，避免中途频繁弹窗。"""
        ver, snap = scan_sources(self.project_dir)
        with self._lock:
            changed = [
                rel
                for rel, sig in snap.items()
                if self._applied_snapshot.get(rel) != sig
            ]
            removed = [
                rel for rel in self._applied_snapshot if rel not in snap
            ]
            self.changed_files = sorted(set(changed + removed))
            if ver == self.applied_version:
                ver = f"pub-{int(time.time() * 1000)}"
            self.current_version = ver
            self.update_summary = (summary or "").strip() or None
            self.recommended_mode = "restart" if mode == "restart" else "reload"
            self.last_error = None
        return self.status_dict()

    def mark_dirty(self) -> Dict[str, object]:
        return self.publish_update()

    def trigger_reload(self, mode: str = "reload") -> Tuple[int, Dict[str, object]]:
        with self._lock:
            if not self.attached or self._attach_proc is None or self._attach_proc.poll() is not None:
                return 503, {
                    **self.status_dict(),
                    "ok": False,
                    "error": "热更新通道尚未连接，请稍候重试",
                }
            if self.reloading:
                return 409, {
                    **self.status_dict(),
                    "ok": False,
                    "error": "正在加载新版本，请稍候",
                }
            self.reloading = True
            self.last_error = None
            self._reload_result_ok = False
            self._reload_result_error = None
            self._reload_done.clear()

        started = time.monotonic()
        target_ver, target_snap = scan_sources(self.project_dir)
        try:
            key = "R" if mode == "restart" else "r"
            sent = False
            if self._pid_file.exists():
                try:
                    pid = int(self._pid_file.read_text().strip())
                    sig = signal.SIGUSR2 if mode == "restart" else signal.SIGUSR1
                    os.kill(pid, sig)
                    sent = True
                except Exception:
                    sent = False
            if not sent and self._attach_proc and self._attach_proc.stdin:
                self._attach_proc.stdin.write(key)
                self._attach_proc.stdin.flush()
                sent = True
            if not sent:
                raise RuntimeError("无法向 flutter attach 发送热更新信号")

            finished = self._reload_done.wait(timeout=15.0)
            elapsed_ms = int((time.monotonic() - started) * 1000)
            with self._lock:
                self.reloading = False
                if finished and self._reload_result_ok:
                    self.current_version = target_ver
                    self.applied_version = target_ver
                    self._applied_snapshot = target_snap
                    self.changed_files = []
                    self.update_summary = None
                    self.recommended_mode = "reload"
                    self.last_reload_ms = elapsed_ms
                    self.last_error = None
                    return 200, {**self.status_dict(), "ok": True}
                err = self._reload_result_error or (
                    "热更新超时，请检查 Dart 编译输出" if not finished else "热更新被拒绝"
                )
                self.last_error = err
                return 500, {**self.status_dict(), "ok": False, "error": err}
        except Exception as exc:
            with self._lock:
                self.reloading = False
                self.last_error = str(exc)
                return 500, {**self.status_dict(), "ok": False, "error": str(exc)}


def make_handler(controller: HotUpdateController):
    class Handler(http.server.BaseHTTPRequestHandler):
        def _send_json(self, code: int, payload: Dict[str, object]) -> None:
            raw = json.dumps(payload, ensure_ascii=False).encode("utf-8")
            self.send_response(code)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)

        def log_message(self, format: str, *args) -> None:
            # 保持日志清爽，只在 reload 或出错时打印
            if "/status" not in (args[0] if args else ""):
                super().log_message(format, *args)

        def do_GET(self) -> None:
            if self.path.split("?")[0] == "/status":
                self._send_json(200, controller.status_dict())
                return
            self._send_json(404, {"error": "not found"})

        def do_POST(self) -> None:
            path = self.path.split("?")[0]
            length = int(self.headers.get("Content-Length", "0") or "0")
            body = {}
            if length > 0:
                try:
                    body = json.loads(self.rfile.read(length).decode("utf-8"))
                except Exception:
                    body = {}
            if path == "/reload":
                req_mode = body.get("mode") if isinstance(body, dict) else None
                effective_mode = (
                    "restart"
                    if controller.recommended_mode == "restart"
                    or req_mode == "restart"
                    else "reload"
                )
                code, payload = controller.trigger_reload(mode=effective_mode)
                self._send_json(code, payload)
                return
            if path == "/publish":
                summary = body.get("summary") if isinstance(body, dict) else None
                mode = body.get("mode", "reload") if isinstance(body, dict) else "reload"
                self._send_json(
                    200,
                    controller.publish_update(
                        summary=str(summary) if summary else None,
                        mode=str(mode),
                    ),
                )
                return
            if path == "/mark-dirty":
                self._send_json(200, controller.mark_dirty())
                return
            self._send_json(404, {"error": "not found"})

    return Handler


def main() -> int:
    parser = argparse.ArgumentParser(description="COSLINK-Flutter 本地热更新代码服务器")
    parser.add_argument("--port", type=int, default=8090, help="HTTP 监听端口（默认 8090）")
    parser.add_argument("--apk", default=DEFAULT_APK, help="debug APK 路径")
    parser.add_argument("--flutter", default=DEFAULT_FLUTTER, help="flutter 可执行文件路径")
    parser.add_argument("--api-base", default="http://127.0.0.1:8000/api/v1")
    parser.add_argument("--no-apksim", action="store_true", help="不自动启动 APKSim（配合 --debug-url 使用）")
    parser.add_argument("--auto-watch", action="store_true", help="开启文件保存自动提醒（默认关闭，需调用 POST /publish 统一推送）")
    parser.add_argument("--debug-url", default=None, help="手动指定 Dart VM Service URL")
    parser.add_argument("--device-id", default=None, help="手动指定 adb 设备 ID")
    args = parser.parse_args()

    hot_url = f"http://127.0.0.1:{args.port}"
    controller = HotUpdateController(
        project_dir=PROJECT_DIR,
        flutter_bin=args.flutter,
        apk_path=args.apk,
        api_base=args.api_base,
        hot_update_url=hot_url,
        launch_apksim=not args.no_apksim,
        auto_watch=args.auto_watch,
        debug_url=args.debug_url,
        device_id=args.device_id,
    )

    server = http.server.ThreadingHTTPServer(("127.0.0.1", args.port), make_handler(controller))

    def _shutdown(signum, frame) -> None:
        print("\n[hot-update] 正在停止热更新服务与 APKSim…", flush=True)
        threading.Thread(target=server.shutdown, daemon=True).start()

    signal.signal(signal.SIGINT, _shutdown)
    signal.signal(signal.SIGTERM, _shutdown)

    try:
        controller.start()
        print(f"[hot-update] 本地代码服务器已监听 {hot_url} (/status, /reload)", flush=True)
        server.serve_forever()
    finally:
        controller.stop()
        server.server_close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
