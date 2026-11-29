# Implementation: From a QR Code to a 3D Model in AR

**Author:** Mario Cuéllar
## Tech stack

- **Unity 6** (6000.6) with the Universal Render Pipeline

- **AR Foundation 6.6 + ARCore**: Android only, minimum API level 28

- **ZXing.Net** (`zxing.unity.dll`) to decode QR codes

- **glTFast 6.20** to download and load glTF/GLB models at runtime

- **TextMeshPro** for a debug label on screen

We started from Unity's Mobile AR template and removed the parts we didn't need (object spawner, menus, tutorials, ARKit) with a small editor script, `ARTemplateCleanup.cs`. We kept plane detection running without visuals, so we can later place models on the floor.
## Architecture

The app has two scripts, connected by one C# event:

```
AR camera > QRReader > OnQRDetected(string) > QRModelLoader > glTFast > model in scene
```

`QRReader` turns camera frames into text. `QRModelLoader` turns that text into a model. Neither knows how the other works, so either can be replaced on its own.
## Reading QR codes from the AR camera

ARCore controls the camera, so we can't use a normal `WebCamTexture`. Instead, `QRReader` gets the latest frame from AR Foundation as an `XRCpuImage`. Three choices kept the scanning fast:

1. **Use only the brightness data.** The camera image is in YUV format. Its first plane (Y) is the grayscale image, and that is all a QR decoder needs. We copy that plane straight into ZXing's `PlanarYUVLuminanceSource`, so we never convert the frame to RGB.

2. **Decode on a background thread.** Decoding can take tens of milliseconds and would freeze the AR view. We run it with `Task.Run`. Unity's API can only be called from the main thread, so the background thread just stores the result, and `Update()` picks it up:

   ```csharp
   string result = Interlocked.Exchange(ref pendingResult, null);

   if (result != null) HandleResult(result);
   ```
  
   A `volatile bool decoding` flag makes sure only one decode runs at a time. We also scan at most every 0.2 s.

3. **Use a higher camera resolution.** ARCore gives the CPU 640×480 images by default. At that size, a QR code only decodes when it almost fills the screen. Once the AR session is running, we choose the largest camera configuration up to 1920 px wide. The list of configurations is empty until the session starts, so the script tries again every frame until it gets one.

When the reader decodes a new code (not the same one as last time), the phone vibrates and the script fires `OnQRDetected`.
## Turning the text into a model

The QR codes from our [XRQR test server](https://xrqr-d3574c.gitlab.io/) don't contain a URL. They contain an ID, like `XRQR:00001JC6TDGVNV34XRA2CW6FBW`. `QRModelLoader.ResolveUrl` handles two cases:

- If the text is already an `http(s)` URL, it is used as is.

- If it starts with `XRQR:`, the script takes the ID, escapes it, and puts it into a URL template: `https://xrqr-d3574c.gitlab.io/{id}`.

The prefix and the template can be changed in the Inspector, so the same app can use a different model server.

Then glTFast downloads and builds the model asynchronously:

```csharp

var gltf = new GltfImport();

bool ok = await gltf.Load(url);

// ...

currentModel.transform.SetPositionAndRotation(

    cam.position + cam.forward * distance,          // 1.5 m in front of the camera

    Quaternion.Euler(0, cam.eulerAngles.y, 0));      // turn with the camera, but stay upright

await gltf.InstantiateMainSceneAsync(currentModel.transform);

```

We only copy the camera's yaw. Otherwise, a model scanned while the phone points down would appear tilted. A `loading` flag ignores new scans while a download is running. A new model replaces the old one. Every step is also written to the on-screen debug label, which helped a lot when testing on the phone.
## Testing

We tested on a Samsung Galaxy S8 (Android 9) over USB, reading `Debug.Log` output with `adb logcat`. Most problems, like the camera resolution, only showed up on the real device.
## Limitations and next steps

- **The model is not anchored.** It is placed relative to the camera, not on a real surface. Plane detection is still running, so the next step is to raycast onto the floor and attach the model to an `ARAnchor`.

- **One model at a time**, and no caching.
