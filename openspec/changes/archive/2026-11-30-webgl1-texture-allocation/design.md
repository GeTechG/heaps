## Context

The JavaScript and native drivers use different texture allocation APIs. JavaScript currently assumes immutable storage, including when the constructor selected WebGL 1. The uploads assume the image levels have already been allocated.

## Decisions

- Use the existing context version check to select immutable storage on WebGL 2 and allocate individual image levels on WebGL 1. Use the same dimensions for allocation and the subsequent uploads.
- Use WebGL 1 format and type pairs for color formats supported by the context. Define compressed image levels when their data is uploaded.
- Apply the context version check to sampler parameters introduced in WebGL 2 so a successful allocation can be sampled without GL errors.
- Check for `WEBGL_depth_texture` before providing a depth texture to a 2D scene on WebGL 1. The scene can still draw its color textures when the extension is absent.

## Verification

Run the same sprite scene through both Chromium contexts and check its output pixels and GL errors. The regression covers bitmap and pixel uploads, power-of-two mip levels and drawing on WebGL 1 without depth textures.
