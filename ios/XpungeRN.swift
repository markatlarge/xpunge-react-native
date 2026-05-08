import Foundation

typealias RNResolve = @convention(block) (_ value: Any?) -> Void
typealias RNReject  = @convention(block) (_ code: String?, _ message: String?, _ error: Error?) -> Void

@objc(XpungeRN)
class XpungeRN: NSObject {

    private let detector = XpungeDetector()
    private let queue = DispatchQueue(label: "com.xpunge.rn.inference", qos: .userInitiated)

    @objc func initialize(_ apiKey: String,
                          resolve: @escaping RNResolve,
                          reject: @escaping RNReject) {
        queue.async {
            do {
                try self.detector.initialize(apiKey: apiKey)
                resolve(nil)
            } catch {
                reject("INIT_ERROR", error.localizedDescription, error)
            }
        }
    }

    @objc func analyzeImage(_ base64: String,
                            resolve: @escaping RNResolve,
                            reject: @escaping RNReject) {
        queue.async {
            guard let data = Data(base64Encoded: base64) else {
                reject("INVALID_ARGUMENT", "Could not decode base64 image data", nil)
                return
            }
            let results = self.detector.analyzeImage(data: data)
            resolve(results)
        }
    }

    @objc func analyzeFile(_ filePath: String,
                           resolve: @escaping RNResolve,
                           reject: @escaping RNReject) {
        queue.async {
            let results = self.detector.analyzeFile(path: filePath)
            resolve(results)
        }
    }

    @objc static func requiresMainQueueSetup() -> Bool { false }
}
