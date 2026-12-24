import Foundation
import CommonCrypto

// 与 APK 完全一致的加密 / 请求层
// 重要：手机网络对 .xyz 域名有 DNS 污染（会解析到 14.31.160.177 / 14.146.10.109 这类死 IP）
// 所以这里把真实 IP 放在第一位，域名只做兜底
struct Api {
    static let keyStr = "666cZgxFh9OQpbeL"
    static let ivStr  = "0851649102654985"
    static let device = "mHRczF6Lf6cFiWXQ8v9eYMj5W+oYanCVWvVxRfFwvoQ="
    static let hosts  = ["8.217.154.97", "20261003app595.8848api.xyz"]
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

    /// 依次尝试主机；只有拿到"像服务器"的应答（含 errorCode / success）才接受
    static func request(path: String, body: [String: Any], token: String?,
                        done: @escaping ([String: Any]?, String) -> Void) {
        let param = encParam(body)
        let payload = "param=" + (param.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? param)
        let data = payload.data(using: .utf8)
        tryHost(index: 0, path: path, data: data, token: token, done: done)
    }

    private static func tryHost(index: Int, path: String, data: Data?, token: String?,
                                done: @escaping ([String: Any]?, String) -> Void) {
        guard index < hosts.count else {
            DispatchQueue.main.async { done(nil, "所有线路都失败了（网络或 DNS 问题）") }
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
            if let d = d, let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
               obj["errorCode"] != nil || obj["success"] != nil {
                DispatchQueue.main.async { done(obj, hosts[index]) }
            } else {
                // 这条线路返回的不是服务器应答（被劫持 / 空响应）→ 换下一条
                tryHost(index: index + 1, path: path, data: data, token: token, done: done)
            }
        }.resume()
    }

    static func qs() -> String {
        var comps = URLComponents()
        comps.queryItems = [URLQueryItem(name: "osType", value: "2"),
                            URLQueryItem(name: "version", value: version)]
        return comps.query ?? ""
    }

    /// 发码：8011 = 需要校验（短信会下发）
    static func sendCode(phone: String, pwd: String, done: @escaping ([String: Any]?, String) -> Void) {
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
        request(path: "/user/captcha/loginV591" + qs(), body: body, token: nil, done: done)
    }

    /// 校验短信码换 token
    static func verify(phone: String, pwd: String, code: String, done: @escaping ([String: Any]?, String) -> Void) {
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
        request(path: "/user/loginTwiceV591" + qs(), body: body, token: nil, done: done)
    }

    /// 拉用户信息（https，验证 token 是否有效）
    static func getMyInfo(token: String, done: @escaping ([String: Any]?) -> Void) {
        let uid = token.split(separator: "_").first.map(String.init) ?? ""
        let param = encParam(["userId": uid, "apiUserId": uid])
        guard let url = URL(string: "https://a240.luckyyun.com/user/getMyInfoV300") else {
            done(nil); return
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 15
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        req.setValue(token, forHTTPHeaderField: "api-token")
        req.setValue("2", forHTTPHeaderField: "osType")
        req.setValue(device, forHTTPHeaderField: "uuid")
        req.httpBody = ("param=" + (param.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? param)).data(using: .utf8)
        URLSession.shared.dataTask(with: req) { d, _, _ in
            if let d = d, let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
               (obj["success"] as? Bool) == true {
                DispatchQueue.main.async { done(obj["data"] as? [String: Any]) }
            } else {
                DispatchQueue.main.async { done(nil) }
            }
        }.resume()
    }
}
