// Kopiert die Dateien der Erkennung (MediaPipe Pose, Apache-Lizenz 2.0) nach src/pose. Das "lite"-Modell wird nicht gebraucht.
const fs = require('fs'), path = require('path'), R = path.join(__dirname, '..'), from = path.join(R, 'node_modules/@mediapipe/pose'), to = path.join(R, 'src/pose');
fs.mkdirSync(to, { recursive: true });
for (const f of fs.readdirSync(from)) if (!/_lite\.|\.d\.ts$/.test(f) && fs.statSync(path.join(from, f)).isFile()) { fs.copyFileSync(path.join(from, f), path.join(to, f)); fs.chmodSync(path.join(to, f), 0o644); }
for (const f of ['pose.js', 'pose_landmark_full.tflite', 'pose_landmark_heavy.tflite', 'pose_solution_simd_wasm_bin.wasm', 'pose_web.binarypb']) if (!fs.existsSync(path.join(to, f))) throw new Error('fehlt: ' + f);
