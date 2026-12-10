// camtest [index] [seconds] [default]
// Lists the video formats macOS offers for the camera whose name contains "Amba". With an index it
// opens that format and counts the frames delivered in the given time (default 5 s). With the third
// argument "default" it does not select a format and lets the system pick, which is what FaceTime,
// Photo Booth and similar applications do. macOS only (AVFoundation); needs camera permission.
import AVFoundation
import Foundation

func fourcc(_ v: FourCharCode) -> String {
    let b = [UInt8((v >> 24) & 255), UInt8((v >> 16) & 255), UInt8((v >> 8) & 255), UInt8(v & 255)]
    return String(bytes: b, encoding: .ascii) ?? String(format: "%08x", v)
}
final class Counter: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    var n = 0; var first: Date?
    func captureOutput(_ o: AVCaptureOutput, didOutput s: CMSampleBuffer, from c: AVCaptureConnection) {
        if first == nil { first = Date() }
        n += 1
    }
}
let ds = AVCaptureDevice.DiscoverySession(deviceTypes: [.external], mediaType: .video, position: .unspecified)
guard let dev = ds.devices.first(where: { $0.localizedName.contains("Amba") }) else { print("camera \"Amba\" not found"); exit(1) }
print("device:", dev.localizedName, "active format:", fourcc(CMFormatDescriptionGetMediaSubType(dev.activeFormat.formatDescription)),
      CMVideoFormatDescriptionGetDimensions(dev.activeFormat.formatDescription))
for (i, f) in dev.formats.enumerated() {
    let d = CMVideoFormatDescriptionGetDimensions(f.formatDescription)
    let r = f.videoSupportedFrameRateRanges.map { String(format: "%.0f", $0.maxFrameRate) }.joined(separator: ",")
    print(i, fourcc(CMFormatDescriptionGetMediaSubType(f.formatDescription)), "\(d.width)x\(d.height)", "fps", r)
}
let args = CommandLine.arguments
guard args.count > 1, let idx = Int(args[1]), idx < dev.formats.count else { exit(0) }
let secs = args.count > 2 ? Double(args[2]) ?? 5 : 5
let session = AVCaptureSession()
let input = try AVCaptureDeviceInput(device: dev)
session.addInput(input)
let out = AVCaptureVideoDataOutput(); let c = Counter()
out.setSampleBufferDelegate(c, queue: DispatchQueue(label: "q"))
session.addOutput(out)
if args.count > 3 && args[3] == "default" {
    print("keeping the system default (preset \(session.sessionPreset.rawValue))")
} else {
    try dev.lockForConfiguration(); dev.activeFormat = dev.formats[idx]
}
let t0 = Date(); session.startRunning()
if !(args.count > 3 && args[3] == "default") { dev.unlockForConfiguration() }
Thread.sleep(forTimeInterval: secs)
let f = dev.activeFormat
let d = CMVideoFormatDescriptionGetDimensions(f.formatDescription)
print("result: format", fourcc(CMFormatDescriptionGetMediaSubType(f.formatDescription)), "\(d.width)x\(d.height)", "frames", c.n,
      "first after", c.first.map { String(format: "%.2f s", $0.timeIntervalSince(t0)) } ?? "-")
session.stopRunning()
