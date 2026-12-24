import UIKit

// 原生登录页：手机号 + 密码 → 发码 → 短信码 → 换 token
final class LoginViewController: UIViewController {

    private let phoneField = UITextField()
    private let pwdField = UITextField()
    private let codeField = UITextField()
    private let sendBtn = UIButton(type: .system)
    private let okBtn = UIButton(type: .system)
    private let msgLabel = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.09, green: 0.03, blue: 0.05, alpha: 1)

        let title = UILabel()
        title.text = "大港澳"
        title.textColor = UIColor(red: 0.95, green: 0.79, blue: 0.41, alpha: 1)
        title.font = UIFont.boldSystemFont(ofSize: 30)
        title.textAlignment = .center
        title.frame = CGRect(x: 0, y: 100, width: view.bounds.width, height: 44)
        view.addSubview(title)

        let sub = UILabel()
        sub.text = "安卓身份登录"
        sub.textColor = .lightGray
        sub.font = UIFont.systemFont(ofSize: 13)
        sub.textAlignment = .center
        sub.frame = CGRect(x: 0, y: 146, width: view.bounds.width, height: 20)
        view.addSubview(sub)

        let w = view.bounds.width - 48
        phoneField.frame = CGRect(x: 24, y: 200, width: w, height: 46)
        pwdField.frame = CGRect(x: 24, y: 256, width: w, height: 46)
        sendBtn.frame = CGRect(x: 24, y: 316, width: w, height: 48)
        codeField.frame = CGRect(x: 24, y: 384, width: w, height: 46)
        okBtn.frame = CGRect(x: 24, y: 444, width: w, height: 48)
        msgLabel.frame = CGRect(x: 24, y: 504, width: w, height: 80)

        for f in [phoneField, pwdField, codeField] {
            f.backgroundColor = UIColor(white: 1, alpha: 0.08)
            f.textColor = .white
            f.layer.cornerRadius = 8
            f.layer.borderWidth = 1
            f.layer.borderColor = UIColor(white: 1, alpha: 0.15).cgColor
            f.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 1))
            f.leftViewMode = .always
            view.addSubview(f)
        }
        phoneField.placeholder = "手机号"
        phoneField.keyboardType = .numberPad
        pwdField.placeholder = "密码"
        pwdField.isSecureTextEntry = true
        codeField.placeholder = "短信验证码（先点下面发码）"
        codeField.keyboardType = .numberPad

        style(sendBtn, title: "获取验证码", bg: UIColor(white: 1, alpha: 0.12),
              fg: UIColor(red: 0.95, green: 0.79, blue: 0.41, alpha: 1))
        style(okBtn, title: "提交验证码并登录",
              bg: UIColor(red: 0.64, green: 0.07, blue: 0.15, alpha: 1),
              fg: UIColor(red: 0.95, green: 0.79, blue: 0.41, alpha: 1))

        msgLabel.numberOfLines = 0
        msgLabel.textColor = .lightGray
        msgLabel.font = UIFont.systemFont(ofSize: 12)
        view.addSubview(msgLabel)

        sendBtn.addTarget(self, action: #selector(sendCode), for: .touchUpInside)
        okBtn.addTarget(self, action: #selector(doVerify), for: .touchUpInside)

        // 已存 token 直接进主页
        if let t = UserDefaults.standard.string(forKey: "dd_token"), !t.isEmpty {
            enter()
        }
    }

    private func style(_ b: UIButton, title: String, bg: UIColor, fg: UIColor) {
        b.setTitle(title, for: .normal)
        b.backgroundColor = bg
        b.setTitleColor(fg, for: .normal)
        b.titleLabel?.font = UIFont.boldSystemFont(ofSize: 15)
        b.layer.cornerRadius = 8
        view.addSubview(b)
    }

    private func msg(_ s: String) { msgLabel.text = s }

    @objc private func sendCode() {
        let phone = (phoneField.text ?? "").trimmingCharacters(in: .whitespaces)
        let pwd = pwdField.text ?? ""
        guard phone.count == 11, pwd.count > 0 else { msg("手机号或密码不对"); return }
        msg("正在请求短信…")
        sendBtn.isEnabled = false
        Api.sendCode(phone: phone, pwd: pwd) { [weak self] r in
            guard let self = self else { return }
            self.sendBtn.isEnabled = true
            guard let r = r else { self.msg("网络失败，请重试"); return }
            let code = r["errorCode"] as? Int ?? Int("\(r["errorCode"] ?? "")") ?? -1
            let m = r["msg"] as? String ?? ""
            if code == 8011 || m.contains("校验") || m.contains("异常") {
                self.msg(m.isEmpty ? "短信已下发，请查收" : m)
            } else if (r["success"] as? Bool) == true {
                self.msg("已登录（无需验证码）")
                if let d = r["data"] as? [String: Any], let t = Self.token(in: d) {
                    self.save(t); self.enter()
                }
            } else {
                self.msg("失败：" + (m.isEmpty ? "未知" : m))
            }
        }
    }

    @objc private func doVerify() {
        let phone = (phoneField.text ?? "").trimmingCharacters(in: .whitespaces)
        let pwd = pwdField.text ?? ""
        let code = (codeField.text ?? "").trimmingCharacters(in: .whitespaces)
        guard phone.count == 11, pwd.count > 0, code.count >= 4 else { msg("填完整再提交"); return }
        msg("正在校验…")
        Api.verify(phone: phone, pwd: pwd, code: code) { [weak self] r in
            guard let self = self else { return }
            guard let r = r else { self.msg("网络失败"); return }
            let m = r["msg"] as? String ?? ""
            if (r["success"] as? Bool) == true, let d = r["data"] as? [String: Any],
               let t = Self.token(in: d) {
                self.save(t)
                self.msg("登录成功")
                self.enter()
            } else {
                self.msg("失败：" + (m.isEmpty ? "验证码不对或已过期" : m))
            }
        }
    }

    private static func token(in d: [String: Any]) -> String? {
        if let t = d["token"] as? String, !t.isEmpty { return t }
        if let t = d["apiToken"] as? String, !t.isEmpty { return t }
        return nil
    }

    private func save(_ t: String) {
        UserDefaults.standard.set(t, forKey: "dd_token")
    }

    private func enter() {
        let nav = UINavigationController(rootViewController: WebController())
        nav.modalPresentationStyle = .fullScreen
        nav.isNavigationBarHidden = true
        if let w = view.window {
            w.rootViewController = nav
        }
    }
}