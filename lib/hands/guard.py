"""What Hands holds for the person and what it never does (docs/hands.md, "What it will not do without you").

Kept apart from the loop that acts (engine.py), so the lines it will not cross are read in one place: an act that
cannot be taken back waits for a yes to exactly that act (IRREVERSIBLE, fp()); a password, a card or a code is never
typed (secret_part(), card()); and nothing here ever ends the session (ends_session(), ends_session_keys(),
ends_session_tool(), SESSION_SHELL). These read names and lines; engine.py enforces them before anything is sent.
"""
from __future__ import annotations

import glob
import hashlib
import json
import os
import re


def _any(words: str, bare: str = "", flags=re.I):
    """One pattern of many words: those of `words` stand alone as words; those of `bare` anywhere in the name, for the
    scripts that write no spaces between words (Chinese, Japanese), or join their endings to them (Arabic, Korean)."""
    one = r"(?<!\w)(?:%s)(?!\w)" % "|".join(w for w in words.split("|") if w)
    return re.compile("%s|%s" % (one, bare) if bare else one, flags)


# What reads as an act that cannot be taken back: sending, posting, paying, buying, deleting, submitting. In the
# languages Takumi speaks, and in those the apps and pages in front of it are most often in: an app need not be in the
# person's language. One word too many costs a question; one missing would send without one.
IRREVERSIBLE = _any(
    r"send|post|publish|tweet|pay|buy|purchase|place (?:the |your )?(?:order|bid)|order now|book now|reserve now|check ?out|"
    r"delete|erase|wipe|discard|empty (?:the )?(?:trash|bin)|factory reset|submit|transfer|withdraw|donate|subscribe|"
    r"sign and send|confirm (?:the |your )?(?:purchase|payment|order|booking|transfer)|(?:close|delete) (?:my |your )?account|"
    # German
    r"senden|absenden|abschicken|verschicken|posten|veröffentlichen|bezahlen|zahlen|kaufen|(?:zahlungspflichtig )?bestellen|"
    r"bestellung (?:aufgeben|abschließen)|buchen|zur kasse|löschen|verwerfen|papierkorb leeren|einreichen|überweisen|spenden|abonnieren|"
    r"(?:zahlung|kauf|bestellung|buchung) bestätigen|konto (?:löschen|schließen)|"
    # Spanish
    r"enviar|publicar|twittear|pagar|comprar|(?:hacer|realizar|finalizar) (?:el |la )?(?:pedido|compra|pago)|reservar|tramitar pedido|"
    r"eliminar|borrar|descartar|vaciar (?:la )?papelera|presentar|transferir|retirar|donar|suscribirse|"
    r"confirmar (?:el |la )?(?:compra|pago|pedido|reserva)|"
    # French
    r"envoyer|publier|poster|tweeter|payer|acheter|commander|passer (?:la |ma )?commande|réserver|supprimer|effacer|"
    r"vider la corbeille|soumettre|transférer|virer|retirer|faire un don|s[’']abonner|"
    r"(?:valider|confirmer) (?:l[’']achat|(?:le |la |mon |ma )?(?:paiement|commande|réservation|virement))|"
    # Portuguese
    r"postar|tuitar|finalizar (?:a )?(?:compra|pedido)|fazer (?:o )?pedido|excluir|apagar|deletar|esvaziar (?:a )?lixeira|"
    r"submeter|doar|assinar|inscrever-se|confirmar (?:a |o )?(?:compra|pagamento|pedido|reserva)|"
    # Swahili
    r"tuma|chapisha|lipa|nunua|agiza|futa|safisha taka|wasilisha|hamisha pesa|changia|jiandikishe|thibitisha (?:malipo|ununuzi|agizo)|"
    # Italian, Dutch, Polish, Turkish, Russian, Indonesian, Vietnamese
    r"invia|inviare|pubblica|paga|acquista|compra|ordina|effettua (?:l[’']ordine|il pagamento)|elimina|cancella|svuota (?:il )?cestino|dona|abbonati|"
    r"verzenden|versturen|verstuur|plaatsen|publiceren|betalen|kopen|bestelling plaatsen|verwijderen|wissen|indienen|overmaken|doneren|abonneren|"
    r"wyślij|opublikuj|zapłać|kup|zamów|usuń|prześlij|przelej|subskrybuj|"
    r"gönder|yayınla|paylaş|öde|satın al|sipariş ver|sil|abone ol|"
    r"отправить|опубликовать|оплатить|заплатить|купить|заказать|оформить заказ|удалить|очистить корзину|перевести|подписаться|"
    r"kirim|terbitkan|bayar|beli|pesan|hapus|"
    r"gửi|đăng|thanh toán|mua|đặt hàng|xóa|xoá",
    # Chinese, Japanese, Korean, Arabic, Hindi
    r"发送|發送|发布|發佈|发表|發表|付款|支付|付钱|购买|購買|下单|下單|提交|结账|結帳|结算|删除|刪除|清空|转账|轉帳|捐款|捐赠|订阅|訂閱|"
    r"送信|投稿|公開する|支払|購入|買う|注文|予約する|削除|消去|空にする|提出|振込|振り込|送金|寄付|申し込|申込|"
    r"보내기|전송|게시|결제|구매|주문|삭제|비우기|제출|송금|기부|구독|"
    r"إرسال|أرسل|نشر|انشر|دفع|ادفع|شراء|اشتر|اطلب|حذف|احذف|تحويل|تبرع|اشتراك|"
    r"भेजें|पोस्ट करें|भुगतान|खरीदें|हटाएं|हटाएँ|जमा करें")
# Of these, the ones that move money: the question then says how much, where the window does.
PAYS = _any(r"pay|buy|purchase|place (?:the |your )?(?:order|bid)|order now|book now|reserve now|check ?out|transfer|withdraw|donate|"
            r"confirm (?:the |your )?(?:purchase|payment|order|booking|transfer)|bezahlen|zahlen|kaufen|(?:zahlungspflichtig )?bestellen|buchen|"
            r"zur kasse|überweisen|spenden|(?:zahlung|kauf|bestellung|buchung) bestätigen|pagar|comprar|reservar|transferir|retirar|donar|"
            r"tramitar pedido|(?:hacer|realizar|finalizar) (?:el |la )?(?:pedido|compra|pago)|payer|acheter|commander|réserver|virer|faire un don|"
            r"doar|fazer (?:o )?pedido|finalizar (?:a )?(?:compra|pedido)|lipa|nunua|agiza|hamisha pesa|changia|paga|acquista|compra|ordina|dona|"
            r"betalen|kopen|bestellen|overmaken|doneren|zapłać|kup|zamów|przelej|öde|satın al|sipariş ver|оплатить|заплатить|купить|заказать|"
            r"bayar|beli|pesan|thanh toán|mua|đặt hàng",
            r"付款|支付|购买|購買|下单|下單|结账|結帳|结算|转账|轉帳|捐款|捐赠|支払|購入|注文|予約する|振込|振り込|送金|寄付|결제|구매|주문|송금|기부|دفع|ادفع|شراء|اشتر|تحويل|تبرع|भुगतान|खरीदें")
# And the ones that delete.
DELETES = _any(r"delete|erase|wipe|discard|empty (?:the )?(?:trash|bin)|factory reset|löschen|verwerfen|papierkorb leeren|eliminar|borrar|descartar|"
               r"vaciar (?:la )?papelera|supprimer|effacer|vider la corbeille|excluir|apagar|deletar|esvaziar (?:a )?lixeira|futa|safisha taka|elimina|"
               r"cancella|svuota (?:il )?cestino|verwijderen|wissen|usuń|sil|удалить|очистить корзину|hapus|xóa|xoá",
               r"删除|刪除|清空|削除|消去|空にする|삭제|비우기|حذف|احذف|हटाएं|हटाएँ")
# A field that says who gets it.
WHO = re.compile(r"^\s*(?:to|recipients?|send to|an|empfänger|para|destinatarios?|à|a|destinataires?|destinatári[oa]s?|kwa|mpokeaji|destinatari[oa]?|aan|"
                 r"ontvangers?|do|odbiorc\w+|kime|alıcı|кому|получател\w+|kepada|penerima|đến|người nhận|宛先|収件人|收件人|받는 ?사람|إلى|المستلم|प्रति|प्राप्तकर्ता)\s*[:：]?\s*$", re.I)
# A window where Ctrl+Enter, or a typed line that ends in Enter, sends.
COMPOSE = _any(r"compose|new message|reply|forward|(?:\w*e?-?)?mail(?:s|box)?|messages?|messenger|chats?|thunderbird|evolution|geary|slack|discord|signal|"
               r"telegram|element|teams|whatsapp|tweet|post|gmail|outlook|verfassen|(?:neue )?nachrichte?n?|antworten|weiterleiten|"
               r"redactar|(?:nuevo )?mensajes?|responder|correo|rédiger|(?:nouveau )?messages?|répondre|courriel|escrever|(?:nova )?mensagem|mensagens|"
               r"ujumbe|barua pepe|scrivi|messaggi[oa]?|rispondi|bericht(?:en)?|beantwoorden|wiadomoś\w+|сообщени\w+|письмо|mesaj\w*",
               r"mail|message|邮件|郵件|消息|訊息|聊天|回复|回覆|メール|メッセージ|チャット|返信|메일|메시지|채팅|رسالة|بريد|محادثة|संदेश")
# A window where Enter by itself sends what is written: a conversation, not a letter.
CHATS = _any(r"chats?|chatgpt|messenger|messages|slack|discord|vesktop|webcord|signal|telegram(?:desktop)?|element|teams|whatsapp|wechat|weixin|qq|viber|"
             r"skype|mattermost|zulip|rocket\.chat|matrix|fractal|nheko|fluffychat|cinny|dino|gajim|irc|polari|hexchat|konversation|threema|"
             r"direct messages?|dms?|nachrichten|mensajes|conversations|mensagens|ujumbe|messaggi|berichten|wiadomości|сообщения|mesajlar",
             r"微信|聊天|消息|訊息|チャット|メッセージ|トーク|채팅|메시지|카카오톡|محادثة|دردشة|चैट")
SEND_KEYS = {"ctrl+return", "ctrl+enter", "ctrl+kp_enter", "super+return", "super+enter"}
# Fields Hands never types into: a password (AT-SPI's "password text", in any language), and by name a PIN, a card, a
# one-time code.
SECRET = _any(r"pass ?(?:word|code|phrase)s?|pin|(?:credit |debit |bank )?card(?: ?(?:number|no\.?))?|cvv2?|cvc2?|security code|one[- ]time(?: \w+)?|otp|2fa|"
              r"two[- ]factor(?: \w+)?|verification(?: \w+)?|code|secret(?: \w+)?|(?:api |access )?token|"
              r"passwor[dt]|kennwort|passphrase|karten?(?:nummer)?|kreditkarten?(?:nummer)?|prüf(?:ziffer|nummer)|sicherheitscode|bestätigungscode|einmal\w+|geheim\w*|"
              r"contraseñas?|clave|(?:número de )?(?:la )?tarjeta|código(?: \w+)*|mots? de passe|(?:numéro de )?carte(?: bancaire)?|cryptogramme|"
              r"senhas?|palavra-passe|(?:número do )?cartão|nenosiri|neno la siri|(?:namba ya )?kadi|msimbo(?: \w+)*|codice(?: \w+)*|carta di credito|"
              r"wachtwoord|kaart(?:nummer)?|hasło|kod(?: \w+)?|şifre|parola|kart numarası|пароль|код(?: \w+)?|номер карты|kata sandi|mật khẩu",
              r"password|passwort|密码|密碼|口令|验证码|驗證碼|卡号|卡號|安全码|动态码|パスワード|暗証|カード番号|認証コード|確認コード|セキュリティコード|ワンタイム|"
              r"비밀번호|카드 ?번호|인증 ?번호|كلمة (?:المرور|السر)|رمز|رقم البطاقة|पासवर्ड|ओटीपी")
NOT_SECRET = _any(r"postal|post ?code|zip(?: code)?|country(?: code)?|area code|promo(?: ?code)?|coupon(?: code)?|discount(?: code)?|gift(?: card| code)?|"
                  r"source code|code block|qr ?code|barcode|business card|sim card|sound card|graphics card|postleitzahl|plz|vorwahl|gutschein\w*|rabattcode|quellcode|"
                  r"código (?:postal|promocional|de (?:descuento|país|área|barras)|fuente)|cupón|code (?:postal|promo|pays|source|barres)|bon de réduction|"
                  r"cep|código (?:promocional|de desconto|fonte)|cupom|msimbo wa posta|codice (?:postale|promo|sconto|fiscale)|postcode|kortingscode|kod pocztowy|"
                  r"posta kodu|почтовый индекс|промокод|kode pos",
                  r"邮政编码|邮编|郵遞區號|优惠|区号|源代码|郵便番号|クーポン|ソースコード|国コード|우편번호|쿠폰|الرمز البريدي|पिन कोड")
CARD_DIGITS = re.compile(r"^[\d \-]{13,23}$")

# Ending the person's session: never done, never asked. A part's name that reads so in any window, and a name that is
# only such a word, in the system's own windows.
_PC = r"(?:computer|system|pc|rechner|equipo|ordenador|sistema|ordinateur|système|computador|kompyuta)"
SESSION_ANYWHERE = _any(
    r"shut\s*down|power\s*off|turn\s+off\s+(?:the\s+)?PC_|(?:restart|reboot)\s+(?:the\s+)?PC_|hibernate|lock\s+(?:the\s+)?screen|"
    r"(?:log|sign)\s*out\s+of\s+(?:the\s+)?(?:session|computer)|end\s+(?:the\s+)?session|suspend\s+(?:the\s+)?PC_|"
    r"herunterfahren|PC_\s+(?:ausschalten|neu\s*starten|sperren)|bildschirm\s+sperren|sitzung\s+beenden|"
    r"(?:apagar|reiniciar|suspender)\s+(?:el\s+|o\s+)?PC_|bloquear\s+(?:la\s+|a\s+)?(?:pantalla|tela|ecrã)|"
    r"(?:éteindre|redémarrer|verrouiller)\s+(?:l[’'])?(?:le\s+)?(?:PC_|écran)|fermer\s+la\s+session|"
    r"desligar\s+(?:o\s+)?PC_|(?:encerrar|terminar)\s+(?:a\s+)?sessão|(?:zima|washa\s+upya)\s+PC_|funga\s+skrini".replace("PC_", _PC),
    r"关机|關機|(?:关闭|重启|重新启动)(?:计算机|电脑|系统)|锁定屏幕|锁屏|注销|シャットダウン|システム終了|電源を切る|(?:コンピュータ|パソコン|システム)ー?を?再起動|画面をロック|休止状態|시스템 종료|화면 잠금")
SESSION_EXACT = re.compile(
    r"^\s*(?:log\s*out|log\s*off|sign\s*out|restart|reboot|suspend|sleep|lock|lock\s+screen|power|power\s+off|turn\s+off|shut\s*down|hibernate|"
    r"quit\s+niri|exit\s+session|end\s+session|abmelden|neu\s*starten|neustart|ausschalten|standby|bereitschaft|ruhezustand|sperren|energie|"
    r"cerrar\s+sesión|reiniciar|suspender|bloquear|apagar|hibernar|energía|se\s+déconnecter|déconnexion|redémarrer|veille|mettre\s+en\s+veille|"
    r"verrouiller|éteindre|arrêter|hiberner|sair|terminar\s+sessão|encerrar\s+sessão|desligar|toka|ondoka|washa\s+upya|zima|lala|funga|"
    r"退出登录|注销|重新启动|重启|睡眠|挂起|休眠|锁定|锁屏|关机|电源|ログアウト|サインアウト|再起動|スリープ|サスペンド|ロック|電源|電源オフ|終了)"
    r"(?:\s+(?:now|jetzt|ahora|maintenant|agora|sasa))?\s*(?:…|\.\.\.)?\s*$", re.I)
SYSTEM_APPS = re.compile(r"^(org\.quickshell|quickshell|qs|takumi[\w.-]*|org\.takumi[\w.-]*|wlogout|wleave|nwg-bar|"
                         r"gnome-session[\w.-]*|org\.gnome\.(?:Shell|SessionManager|Settings|ControlCenter)[\w.-]*|"
                         r"gnome-control-center|lxqt-leave|xfce4-session[\w.-]*|ksmserver[\w.-]*|systemsettings|"
                         r"org\.kde\.(?:ksmserver|systemsettings|plasmashell)[\w.-]*)$", re.I)
SYSTEM_TITLE = _any(r"power|session|shut\s*down|log\s*out|energie|sitzung|abmelden|ausschalten|energía|sesión|apagar|alimentation|éteindre|"
                    r"energia|sessão|desligar|nishati|zima", r"电源|会话|关机|電源|セッション|ログアウト")
MENUS = {"menu", "menu item", "push button menu", "check menu item", "radio menu item"}
# A line that, run, ends the session: typed into a terminal, filled into a field, or spawned by a niri bind.
SESSION_SHELL = re.compile(
    r"^\s*(?:(?:sudo|doas|run0|exec|command)\s+(?:-\S+\s+)*)*"
    r"(?:(?:shutdown|reboot|poweroff|halt)\b"
    r"|systemctl\s+(?:-\S+\s+)*(?:poweroff|reboot|suspend|hibernate|hybrid-sleep|suspend-then-hibernate|halt|kexec|soft-reboot|sleep)\b"
    r"|loginctl\s+(?:-\S+\s+)*(?:lock-sessions?|terminate-(?:session|user|seat)|kill-(?:session|user))\b"
    r"|niri\s+msg\s+(?:-\S+\s+)*action\s+quit\b"
    r"|takumi\s+(?:power\s+(?:off|restart|logout|sleep|hibernate\s+now)|lock)\b"
    r"|(?:swaylock|hyprlock|gtklock|waylock)\b"
    r"|(?:pkill|killall)\s+(?:-\S+\s+)*(?:niri|takumi-session|quickshell)\b)", re.I | re.M)
# Takumi's commands that do (lib/intent.sh offers them as tools named <group>_<name>): power hibernate only with
# "now", power restart except when it only asks whether it can.
SESSION_TOOLS = re.compile(r"^(?:power_(?:logout|off|restart|sleep)|lock_main|session_[\w-]+|settings_erase)$")
# Keys: Takumi's own binds in config/niri/takumi/defaults.kdl (Mod+L locks, Mod+Shift+Ctrl+Q quits niri), the
# console's, and the power keys with any modifier; the home's own niri binds are read when Hands starts.
SESSION_CHORDS = {"super+l", "ctrl+shift+super+q", "ctrl+alt+delete", "ctrl+alt+kp_delete", "ctrl+alt+backspace"}
POWER_KEYS = {"xf86poweroff", "xf86powerdown", "xf86sleep", "xf86suspend", "xf86hibernate", "xf86logoff",
              "xf86screensaver", "xf86standby", "xf86shutdown"}
MODS = ("ctrl", "alt", "shift", "super", "altgr")
MOD_NAMES = {"ctrl": "ctrl", "control": "ctrl", "ctrl_l": "ctrl", "ctrl_r": "ctrl", "control_l": "ctrl", "control_r": "ctrl",
             "shift": "shift", "shift_l": "shift", "shift_r": "shift", "alt": "alt", "alt_l": "alt", "alt_r": "alt",
             "option": "alt", "altgr": "altgr", "iso_level3_shift": "altgr", "super": "super", "super_l": "super",
             "super_r": "super", "logo": "super", "meta": "super", "win": "super", "cmd": "super", "mod4": "super",
             "mod": "super"}
KEY_NAMES = {"del": "delete", "esc": "escape", "enter": "return", "kp_enter": "return", "back_space": "backspace"}
BIND = re.compile(r"^\s*([A-Za-z0-9_]+(?:\+[A-Za-z0-9_]+)*)(?:\s[^{}]*)?\{\s*(.*?)\s*\}")


def chords(combo: str) -> list:
    """"Super+Shift+Ctrl+Q" or "ctrl+alt+Del" as one spelling each ("ctrl+shift+super+q"), chord by chord; niri's
    Mod is Super, as in a session on its own screen."""
    out = []
    for chord in str(combo).split():
        if chord.endswith("++"):
            chord = chord[:-2] + "+plus"
        bits = [b for b in chord.split("+") if b] or ["plus"]
        *mods, key = bits
        held = {MOD_NAMES.get(m.lower(), m.lower()) for m in mods}
        key = KEY_NAMES.get(key.lower(), key.lower())
        if key in MOD_NAMES and not mods:
            held, key = {MOD_NAMES[key]}, ""
        names = [m for m in MODS if m in held] + sorted(held - set(MODS))
        out.append("+".join(names + ([key] if key else [])))
    return out


def niri_session_binds(home: str) -> set:
    """The chords the home's niri config binds to ending the session: quit, or a spawn of a line SESSION_SHELL
    reads as logging out, locking, sleeping or turning the computer off."""
    base = os.path.join(home, ".config", "niri")
    found = set()
    for path in [os.path.join(base, "config.kdl")] + sorted(glob.glob(os.path.join(base, "takumi", "*.kdl"))):
        try:
            with open(path, encoding="utf-8") as f:
                text = f.read()
        except OSError:
            continue
        for line in text.splitlines():
            m = BIND.match(re.sub(r"^\s*//.*", "", line))
            if not m:
                continue
            action = m.group(2)
            spawn = re.match(r"spawn(?:-sh)?\s+(.*)", action)
            line_run = " ".join(re.findall(r'"((?:[^"\\]|\\.)*)"', spawn.group(1))) if spawn else ""
            if re.match(r"quit\b", action) or (line_run and SESSION_SHELL.search(line_run)):
                found.update(chords(m.group(1)))
    return found


def digest(text) -> str:
    """What a yes was given to, for text: a short hash, so the words themselves are kept nowhere new."""
    return hashlib.sha256(str(text if text is not None else "").encode("utf-8")).hexdigest()[:16]


def fp(*bits) -> str:
    """An act as it is about to run, in one comparable line."""
    return json.dumps(bits, ensure_ascii=False, sort_keys=True)


def secret_part(p) -> bool:
    if not p:
        return False
    if str(p.get("role", "")).lower() == "password text" or "password" in (p.get("states") or []):
        return True
    name = str(p.get("name", ""))
    return bool(SECRET.search(name)) and not NOT_SECRET.search(name)


def card(text) -> bool:
    """A line of digits as long as a card's."""
    text = str(text or "").strip()
    return bool(CARD_DIGITS.match(text)) and sum(c.isdigit() for c in text) >= 13


def system_ui(focused) -> bool:
    f = focused or {}
    return bool(SYSTEM_APPS.match(f.get("app_id", "") or "") or SYSTEM_TITLE.search(f.get("title", "") or ""))


def ends_session(name, focused) -> bool:
    """A part's name that reads as logging out, powering off, restarting, sleeping or locking: anywhere when it
    says so in full ("Shut Down…", "Lock Screen"), in the system's own windows when it is only the word."""
    name = str(name or "").strip()
    return bool(name) and bool(SESSION_ANYWHERE.search(name) or (SESSION_EXACT.match(name) and system_ui(focused)))


def ends_session_keys(combo: str, keys) -> bool:
    return any(c in keys or c.split("+")[-1] in POWER_KEYS for c in chords(combo))


def ends_session_tool(name: str, args) -> bool:
    args = [str(a) for a in (args or []) if isinstance(a, (str, int, float))]
    if name == "power_hibernate":
        return "now" in args
    if name == "power_restart" and args == ["--can-firmware"]:
        return False
    return bool(SESSION_TOOLS.match(name))
