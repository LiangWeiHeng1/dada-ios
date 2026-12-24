import Foundation
import CommonCrypto

// 与 APK 完全一致的加密 / 请求层
struct Api {
    static let keyStr = "666cZgxFh9OQpbeL"
    static let ivStr  = "0851649102654985"
    static let device = "mHRczF6Lf6cFiWXQ8v9eYMj5W+oYanCVWvVxRfFwvoQ="
    static let hosts  = ["20261003app595.8848api.xyz", "8.217.154.97"]
    static let port    = 34672
    static let version = "5.9.5"

    static func md5(_ s: String) -> String {
        let d = s.data(using: .utf8)!
        var digest = [UInt8](repeating: 0, count: Int(CC_MD5_DIGEST_LENGTH))
        _ = CC_MD5((d as NSData).bytes, CC_LONG(d.count), &digest)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    static func b64var(_ data: Data) -> String {
        var s = data.base64EncodedString()
        s = s.replacingOccurrences(of: "+", with: "-")
        s = s.replacingOccurrences(of: "/", with: "_")
        while s.hasSuffix("=") { s.removeLast() }
        return s + "@"
    }

    static func aesEncrypt(_ plain: String) -> String {
        let key = keyStr.data(using: .utf8)!
        let iv  = ivStr.data(using: .utf8)!
        let input = plain.data(using: .utf8)!
        let outLen = input.count + kCCBlockSizeAES128
        var out = Data(count: outLen)
        var num = 0
        let ok = out.withUnsafeMutableBytes { outPtr -> Bool in
            input.withUnsafeBytes { inPtr in
                key.withUnsafeBytes { keyPtr in
                    iv.withUnsafeBytes { ivPtr in
                        CCCrypt(CCOperation(kCCEncrypt),
                                CCAlgorithm(kCCAlgorithmAES128),
                                CCOptions(kCCOptionPKCS7Padding),
                                keyPtr.baseAddress, key.count,
                                ivPtr.baseAddress,
                                inPtr.baseAddress, input.count,
                                outPtr.baseAddress, outLen,
                                &num) == CCCryptorStatus(kCCSuccess)
                    }
                }
            }
        }
        if !ok { return "" }
        out.removeSubrange(num..<out.count)
        return b64var(out)
    }

    static func encParam(_ obj: [String: Any]) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: obj, options: []),
              let text = String(data: data, encoding: .utf8) else { return "" }
        return aesEncrypt(text)
    }

    static func headers(token: String?) -> [String: String] {
        var h: [String: String] = [
            "machineModel": "SGT-AL10",
            "os": "android",
            "osType": "2",
            "timestamp": String(Int(Date().timeIntervalSince1970)),
            "uuid": device,
            "sign": String(repeating: "0", count: 32),
            "User-Agent": "okhttp/3.11.0",
            "Content-Type": "application/x-www-form-urlencoded",
        ]
        if let t = token { h["api-token"] = t }
        return h
    }

    /// 依次尝试两个主机，回调在主线程
    static func request(path: String, body: [String: Any], token: String?,
                        done: @escaping ([String: Any]?) -> Void) {
        let param = encParam(body)
        let payload = "param=" + (param.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? param)
        let data = payload.data(using: .utf8)
        tryHost(index: 0, path: path, data: data, token: token, done: done)
    }

    private static func tryHost(index: Int, path: String, data: Data?, token: String?,
                                done: @escaping ([String: Any]?) -> Void) {
        guard index < hosts.count else {
            DispatchQueue.main.async { done(nil) }
            return
        }
        var comps = URLComponents()
        comps.scheme = "http"
        comps.host = hosts[index]
        comps.port = port
        comps.path = path
        guard let url = comps.url else {
            tryHost(index: index + 1, path: path, data: data, token: token, done: done)
            return
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 15
        for (k, v) in headers(token: token) { req.setValue(v, forHTTPHeaderField: k) }
        req.httpBody = data

        URLSession.shared.dataTask(with: req) { d, _, _ in
            if let d = d, let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any] {
                DispatchQueue.main.async { done(obj) }
            } else {
                tryHost(index: index + 1, path: path, data: data, token: token, done: done)
            }
        }.resume()
    }

    /// 发码：8011 = 已下发短信
    static func sendCode(phone: String, pwd: String, done: @escaping ([String: Any]?) -> Void) {
        let body: [String: Any] = [
            "phone": phone,
            "password": md5(pwd),
            "osType": 2,
            "version": version,
            "deviceId": device,
            "machineCode": device,
            "model": "SGT-AL10",
            "brand": "HUAWEI",
            "osVersion": "10",
            "smsCode": "",
            "imgCode": "0000",
        ]
        var comps = URLComponents()
        comps.path = "/user/captcha/loginV591"
        comps.queryItems = [URLQueryItem(name: "osType", value: "2"),
                            URLQueryItem(name: "version", value: version)]
        let q = comps.query ?? ""
        request(path: "/user/captcha/loginV591" + q, body: body, token: nil, done: done)
    }

    /// 校验短信码换 token
    static func verify(phone: String, pwd: String, code: String, done: @escaping ([String: Any]?) -> Void) {
        let body: [String: Any] = [
            "phone": phone,
            "password": md5(pwd),
            "smsCode": code,
            "osType": 2,
            "version": version,
            "deviceId": device,
            "machineCode": device,
            "model": "SGT-AL10",
            "brand": "HUAWEI",
            "osVersion": "10",
        ]
        var comps = URLComponents()
        comps.path = "/user/loginTwiceV591"
        comps.queryItems = [URLQueryItem(name: "osType", value: "2"),
                            URLQueryItem(name: "version", value: version)]
        let q = comps.query ?? ""
        request(path: "/user/loginTwiceV591" + q, body: body, token: nil, done: done)
    }
}