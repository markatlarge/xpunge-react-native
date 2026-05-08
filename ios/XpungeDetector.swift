import CoreML
import Vision
import CoreImage
import CryptoKit
import Security
import CommonCrypto

class XpungeDetector: NSObject {

    private var tier: String = "free"
    private var vnModel: VNCoreMLModel?
    private var visionRequest: VNCoreMLRequest?

    private let classNames = ["anus", "breast", "penis", "rear", "vagina"]
    private let confidenceThreshold: Double = 0.15

    private static let partBMasked: [UInt8] = [
        0xA9, 0x6C, 0x37, 0xAE, 0x79, 0x66, 0x4C, 0x9A,
    ]
    private static let partBMask: [UInt8] = [
        0x09, 0x5E, 0xF9, 0x41, 0xEF, 0x97, 0x32, 0xD7,
    ]
    private static let partC: [UInt8] = [
        0x6B, 0xA6, 0xD1, 0x4C, 0x34, 0x68, 0x18, 0x79,
    ]

    private static func buildSecret() -> [UInt8] {
        let partB = zip(partBMasked, partBMask).map { $0 ^ $1 }
        return XpungeKeyMaterial.partA + partB + partC + XpungeKeyMaterial.partD
    }

    private static func loadOrStoreSecret() -> [UInt8] {
        let service = "com.xpunge.rn.sdk"
        let account = "hmac_secret_v1"
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrSynchronizable as String: false,
            kSecReturnData as String: true,
        ]
        var item: CFTypeRef?
        if SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
           let data = item as? Data, data.count == 32 {
            return Array(data)
        }
        var secret = buildSecret()
        let addQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: Data(secret),
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
            kSecAttrSynchronizable as String: false,
        ]
        SecItemAdd(addQuery as CFDictionary, nil)
        let result = secret
        let secretLen = secret.count
        secret.withUnsafeMutableBufferPointer { $0.baseAddress.map { memset($0, 0, secretLen) } }
        return result
    }

    // MARK: – Public API

    func initialize(apiKey: String) throws {
        tier = try validateKey(apiKey)
        try loadModel()
    }

    func analyzeImage(data: Data) -> [[String: Any]] {
        guard let cgImage = cgImage(from: data) else { return [] }
        return runVision(on: cgImage)
    }

    func analyzeFile(path: String) -> [[String: Any]] {
        guard let cgImage = cgImage(fromFile: path) else { return [] }
        return runVision(on: cgImage)
    }

    // MARK: – Key validation

    private func validateKey(_ apiKey: String) throws -> String {
        let parts = apiKey.split(separator: ".").map(String.init)
        guard parts.count == 3, parts[0] == "xp1" else {
            throw XpungeError.invalidKey("Invalid API key format")
        }
        guard let payloadData = base64UrlDecode(parts[1]),
              let sigData     = base64UrlDecode(parts[2]) else {
            throw XpungeError.invalidKey("Could not decode API key")
        }

        var secretBytes = Self.loadOrStoreSecret()
        let key = SymmetricKey(data: Data(secretBytes))
        let secretBytesLen = secretBytes.count
        secretBytes.withUnsafeMutableBufferPointer { $0.baseAddress.map { memset($0, 0, secretBytesLen) } }
        let mac = HMAC<SHA256>.authenticationCode(for: payloadData, using: key)
        guard Data(mac.prefix(16)) == sigData else {
            throw XpungeError.invalidKey("API key signature invalid")
        }

        guard let payload = try? JSONSerialization.jsonObject(with: payloadData) as? [String: Any] else {
            throw XpungeError.invalidKey("Could not decode payload")
        }

        if let exp = (payload["exp"] as? NSNumber)?.doubleValue, exp > 0 {
            guard Date().timeIntervalSince1970 < exp else {
                throw XpungeError.invalidKey("API key expired")
            }
        }

        let bundleId = Bundle.main.bundleIdentifier ?? ""
        let allowed: [String] = ((payload["pkgs"] as? [String])
            ?? (payload["pkg"] as? String).map { [$0] } ?? [])
            .filter { !$0.isEmpty }
        if !allowed.isEmpty && !allowed.contains(bundleId) {
            throw XpungeError.invalidKey("API key is not registered for bundle '\(bundleId)'")
        }

        return payload["tier"] as? String ?? "free"
    }

    // MARK: – Model loading

    private func loadModel() throws {
        let bundle = Bundle(for: XpungeDetector.self)
        guard let encURL = bundle.url(forResource: "model", withExtension: "mlenc", subdirectory: "Resources") else {
            throw XpungeError.modelNotFound("model.mlenc not found in xpunge bundle")
        }
        let encData = try Data(contentsOf: encURL)
        let tempDir = try decryptModelToTemp(encData)
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let config = MLModelConfiguration()
        config.computeUnits = .all
        let mlModel = try MLModel(contentsOf: tempDir, configuration: config)
        let vn = try VNCoreMLModel(for: mlModel)
        let req = VNCoreMLRequest(model: vn, completionHandler: nil)
        req.imageCropAndScaleOption = .scaleFit
        self.vnModel = vn
        self.visionRequest = req
    }

    private func decryptModelToTemp(_ data: Data) throws -> URL {
        guard data.count > 16 else { throw XpungeError.modelNotFound("Encrypted model data too short") }
        var secretBytes = Self.loadOrStoreSecret()
        let rawKey = Data(SHA256.hash(data: Data(secretBytes)))
        let secretLen = secretBytes.count
        secretBytes.withUnsafeMutableBufferPointer { $0.baseAddress.map { memset($0, 0, secretLen) } }

        let iv = data.prefix(16)
        let ciphertext = data.dropFirst(16)
        var plaintext = Data(count: ciphertext.count + kCCBlockSizeAES128)
        var outLen = 0
        let status = rawKey.withUnsafeBytes { keyPtr in
            iv.withUnsafeBytes { ivPtr in
                ciphertext.withUnsafeBytes { inPtr in
                    plaintext.withUnsafeMutableBytes { outPtr in
                        CCCrypt(CCOperation(kCCDecrypt), CCAlgorithm(kCCAlgorithmAES),
                                CCOptions(kCCOptionPKCS7Padding),
                                keyPtr.baseAddress, rawKey.count, ivPtr.baseAddress,
                                inPtr.baseAddress, ciphertext.count,
                                outPtr.baseAddress, plaintext.count, &outLen)
                    }
                }
            }
        }
        guard status == kCCSuccess else { throw XpungeError.modelNotFound("Model decryption failed: \(status)") }
        plaintext = plaintext.prefix(outLen)

        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("xpunge_\(UUID().uuidString).mlmodelc")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)

        var offset = plaintext.startIndex
        func readUInt32() -> UInt32 {
            let v = plaintext[offset..<plaintext.index(offset, offsetBy: 4)]
                .withUnsafeBytes { $0.load(as: UInt32.self).bigEndian }
            offset = plaintext.index(offset, offsetBy: 4); return v
        }
        func readUInt64() -> UInt64 {
            let v = plaintext[offset..<plaintext.index(offset, offsetBy: 8)]
                .withUnsafeBytes { $0.load(as: UInt64.self).bigEndian }
            offset = plaintext.index(offset, offsetBy: 8); return v
        }
        guard readUInt32() == 0x58504D4C else { throw XpungeError.modelNotFound("Invalid model archive") }
        let numFiles = Int(readUInt32())
        for _ in 0..<numFiles {
            let pathLen = Int(readUInt32())
            let pathEnd = plaintext.index(offset, offsetBy: pathLen)
            guard let relPath = String(data: plaintext[offset..<pathEnd], encoding: .utf8) else {
                throw XpungeError.modelNotFound("Invalid path in model archive")
            }
            offset = pathEnd
            let dataLen = Int(readUInt64())
            let dataEnd = plaintext.index(offset, offsetBy: dataLen)
            let fileData = plaintext[offset..<dataEnd]
            offset = dataEnd
            let fileURL = tempDir.appendingPathComponent(relPath)
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(),
                                                     withIntermediateDirectories: true)
            try fileData.write(to: fileURL)
        }
        return tempDir
    }

    // MARK: – Detection

    private func runVision(on cgImage: CGImage) -> [[String: Any]] {
        guard let req = visionRequest else { return [] }
        do {
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            try handler.perform([req])
            return parseResults(req.results)
        } catch {
            return []
        }
    }

    private func parseResults(_ results: [VNObservation]?) -> [[String: Any]] {
        guard let results = results,
              let obs = results.first as? VNCoreMLFeatureValueObservation,
              let arr = obs.featureValue.multiArrayValue else { return [] }

        let shape = arr.shape.map { $0.intValue }
        guard shape.count == 3, shape[2] == 6 else { return [] }

        let n   = shape[1]
        let ptr = arr.dataPointer.bindMemory(to: Float.self, capacity: n * 6)
        var out: [[String: Any]] = []

        for i in 0..<n {
            let o = i * 6
            let conf = Double(ptr[o + 4])
            guard conf >= confidenceThreshold else { continue }
            let x1 = Double(ptr[o + 0]); let y1 = Double(ptr[o + 1])
            let x2 = Double(ptr[o + 2]); let y2 = Double(ptr[o + 3])
            let classId = Int(ptr[o + 5])
            let label = classId >= 0 && classId < classNames.count ? classNames[classId] : "unknown"
            out.append([
                "label":      label,
                "confidence": conf,
                "x":          max(0, min(1, x1 / 640.0)),
                "y":          max(0, min(1, y1 / 640.0)),
                "width":      max(0, min(1, (x2 - x1) / 640.0)),
                "height":     max(0, min(1, (y2 - y1) / 640.0)),
            ])
        }
        return out
    }

    // MARK: – Image helpers

    private func cgImage(from data: Data) -> CGImage? {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil),
              let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
        return img
    }

    private func cgImage(fromFile path: String) -> CGImage? {
        guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
              let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
        return img
    }

    private func base64UrlDecode(_ s: String) -> Data? {
        var b64 = s.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while b64.count % 4 != 0 { b64 += "=" }
        return Data(base64Encoded: b64)
    }
}

private enum XpungeError: Error, LocalizedError {
    case invalidKey(String)
    case modelNotFound(String)
    var errorDescription: String? {
        switch self {
        case .invalidKey(let msg):    return msg
        case .modelNotFound(let msg): return msg
        }
    }
}
