"""Capture native windows and encode phone-size versions with FFmpeg."""

from pathlib import Path
import subprocess
import imageio_ffmpeg

here = Path(__file__).resolve().parents[1]
out = here / "preview"
ffmpeg = imageio_ffmpeg.get_ffmpeg_exe()
subprocess.run([here / "build/plasma-reel", here / "qml", out, ffmpeg], check=True)


def encode(source, options, filename):
    subprocess.run(
        [
            ffmpeg,
            "-loglevel",
            "error",
            "-y",
            "-i",
            out / source,
            *options,
            out / filename,
        ],
        check=True,
    )


encode(
    "materials.mp4",
    [
        "-an",
        "-vf",
        "scale=648:1152",
        "-c:v",
        "libx264",
        "-preset",
        "fast",
        "-crf",
        "20",
        "-pix_fmt",
        "yuv420p",
        "-movflags",
        "+faststart",
    ],
    "gallery.mp4",
)
encode(
    "gallery.mp4",
    ["-vf", "select='eq(mod(n,90),33)',scale=216:384,tile=7x1", "-frames:v", "1"],
    "materials.png",
)
encode(
    "playground.mp4",
    [
        "-vf",
        "select='eq(n,85)+eq(n,150)+eq(n,304)+eq(n,376)',scale=640:360,tile=2x2",
        "-frames:v",
        "1",
    ],
    "desktop.png",
)
