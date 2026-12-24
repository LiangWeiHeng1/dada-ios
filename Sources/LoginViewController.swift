import UIKit

// 原生登录页：① 手机号+密码+短信码  ② 直接粘 token
final class LoginViewController: UIViewController {

    private let phoneField = UITextField()
    private let pwdField = UITextField()
    private let codeField = UITextField()
    private let tokenField = UITextField()
    private let sendBtn = UIButton(type: .system)
    private let okBtn = UIButton(type: .system)
    private let tokenBtn = UIButton(type: .system)
    private let msgLabel = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.09, green: 0.03, blue: 0.05, alpha: 1)
        let W = view.bounds.width

        let title = UILabel()
        title.text = "大港澳"
        title.textColor = UIColor(red: 0.95, green: 0.79, blue: 0.41, alpha: 1)
        title.font = UIFont.boldSystemFont(ofSize: 30)
        title.textAlignment = .center
        title.frame = CGRect(x: 0, y: 70, width: W, height: 40)
        view.addSubview(title)

        let sub = UILabel()
        sub.text = "安卓身份登录"
        sub.textColor = .lightGray
        sub.font = UIFont.systemFont(ofSize: 13)
        sub.textAlignment = .center
        sub.frame = CGRect(x: 0, y: 112, width: W, height: 18)
        view.addSubview(sub)

        let w = W - 48
        phoneField.frame = CGRect(x: 24, y: 160, width: w, height: 44)
        pwdField.frame   = CGRect(x: 24, y: 212, width: w, height: 44)
        sendBtn.frame    = CGRect(x: 24, y: 266, width: w, height: 44)
        codeField.frame  = CGRect(x: 24, y: 320, width: w, height: 44)
        okBtn.frame      = CGRect(x: 24, y: 372, width: w, height: 44)

        let sep = UILabel()
        sep.text = "—— 或者用 token 直接登录 ——"
        sep.textColor = .gray
        sep.font = UIFont.systemFont(ofSize: 12)
        sep.textAlignment = .center
        sep.frame = CGRect(x: 0, y: 428, width: W, height: 18)
        view.addSubview(sep)

        tokenField.frame = CGRect(x: 24, y: 456, width: w, height: 44)
        tokenBtn.frame   = CGRect(x: 24, y: 508, width: w, height: 44)

        msgLabel.frame = CGRect(x: 24, y: 562, width: w, height: 120)

        for f in [phoneField, pwdField, codeField, tokenField] {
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
        tokenField.placeholder = "api-token（897087_xxx…）"
        tokenField.autocapitalizationType = .none
        tokenField.autocorrectionType = .no

        style(sendBtn, title: "获取验证码", bg: UIColor(white: 1, alpha: 0.12),
              fg: UIColor(red: 0.95, green: 0.79, blue: 0.41, alpha: 1))
        style(okBtn, title: "提交验证码并登录",
              bg: UIColor(red: 0.64, green: 0.07, blue: 0.15, alpha: 1),
              fg: UIColor(red: 0.95, green: 0.79, blue: 0.41, alpha: 1))
        style(tokenBtn, title: "用 token 登录",
              bg: UIColor(white: 1, alpha: 0.12),
              fg: UIColor(red: 0.95, green: 0.79, blue: 0.41, alpha: 1))

        msgLabel.numberOfLines = 0
        msgLabel.textColor = .lightGray
        msgLabel.font = UIFont.systemFont(ofSize: 12)
        view.addSubview(msgLabel)

        sendBtn.addTarget(self, action: #selector(sendCode), for: .touchUpInside)
        okBtn.addTarget(self, action: #selector(doVerify), for: .touchUpInside)
        tokenBtn.addTarget(self, action: #selector(doToken), for: .touchUpInside)

        if let t = UserDefaults.standard.string(forKey: "dd_token"), !t.isEmpty {
            msg("已有 token：" + t.prefix(12) + "…  点下面按钮直接进，或换一个")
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
        guard phone.count == 11, !pwd.isEmpty else { msg("手机号或密码没填对"); return }
        msg("正在请求短信…")
        sendBtn.isEnabled = false
        Api.sendCode(phone: phone, pwd: pwd) { [weak self] r, host in
            guard let self = self else { return }
            self.sendBtn.isEnabled = true
            guard let r = r else { self.msg("网络失败（线路都不通）"); return }
            let code = Int("\(r["errorCode"] ?? "")") ?? -1
            let m = r["msg"] as? String ?? ""
            if code == 8011 || m.contains("校验") {
                self.msg("已走通【\(host)】\n" + (m.isEmpty ? "短信已下发，请查收" : m))
            } else if (r["success"] as? Bool) == true {
                if let d = r["data"] as? [String: Any], let t = Self.token(in: d) {
                    self.save(t); self.msg("已登录（无需验证码）"); self.enter()
                } else {
                    self.msg("返回成功但没拿到 token")
                }
            } else {
                self.msg("失败【\(host)】：" + (m.isEmpty ? "未知" : m))
            }
        }
    }

    @objc private func doVerify() {
        let phone = (phoneField.text ?? "").trimmingCharacters(in: .whitespaces)
        let pwd = pwdField.text ?? ""
        let code = (codeField.text ?? "").trimmingCharacters(in: .whitespaces)
        guard phone.count == 11, !pwd.isEmpty, code.count >= 4 else { msg("填完整再提交"); return }
        msg("正在校验…")
        Api.verify(phone: phone, pwd: pwd, code: code) { [weak self] r, host in
            guard let self = self else { return }
            guard let r = r else { self.msg("网络失败（线路都不通）"); return }
            let m = r["msg"] as? String ?? ""
            if (r["success"] as? Bool) == true, let d = r["data"] as? [String: Any],
               let t = Self.token(in: d) {
                self.save(t)
                self.msg("登录成功，正在进入…")
                self.enter()
            } else {
                self.msg("失败【\(host)】：" + (m.isEmpty ? "验证码不对或已过期" : m))
            }
        }
    }

    @objc private func doToken() {
        var t = (tokenField.text ?? "").trimmingCharacters(in: .whitespaces)
        if t.isEmpty { t = UserDefaults.standard.string(forKey: "dd_token") ?? "" }
        guard !t.isEmpty, t.contains("_") else { msg("token 形如 897087_xxxxx"); return }
        msg("正在校验 token…")
        Api.getMyInfo(token: t) { [weak self] info in
            guard let self = self else { return }
            if let info = info {
                self.save(t)
                let nick = info["nickName"] as? String ?? (info["nickname"] as? String ?? "")
                self.msg("token 有效：" + nick)
                self.enter()
            } else {
                self.msg("token 无效或已过期，换一个新的再试")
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
        nav.isNavigationBarHidden = true
        nav.modalPresentationStyle = .fullScreen
        if let w = view.window {
            w.rootViewController = nav
        }
    }
}
