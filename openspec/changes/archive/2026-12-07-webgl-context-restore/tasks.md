# Tasks

## 1. WebGL context recovery

- [x] 1.1 Restore the JavaScript driver's state and run engine recovery on the browser restore event. Check against the context reset specification with `WebGLContextRestoreTest`.
- [x] 1.2 Add a browser fixture with run instructions. Verify the app callback, rendered pixels and GL error state across forced loss and restoration in WebGL 2 and WebGL 1.
