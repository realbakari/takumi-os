"""The few things said to Hands that it understands by itself, at once and without its engine: go on, wait, stop, and
yes or no to a question it asked (docs/hands.md, "Talking to it").

    kind("Wait, not that one")  -> ""        a new instruction: the engine reads it
    kind("wait")                -> "wait"

Only a whole phrase counts, never a word inside a sentence ("stop the music" is an instruction). Every language Takumi
speaks is understood whatever the desktop's own is: people mix them, and a word for stopping must always work.
"""
from __future__ import annotations

import re
import unicodedata

PHRASES = {
    "go": """go on | go | go ahead | carry on | continue | resume | keep going | next | next step | your turn | done | i'm done | ready
        | weiter | mach weiter | weitermachen | fortsetzen | fahr fort | nächster schritt | du bist dran | fertig
        | sigue | seguir | continúa | continua | continuar | adelante | siguiente | siguiente paso | te toca | listo
        | continue | vas-y | reprends | reprendre | poursuis | étape suivante | suivant | à toi | c'est fait
        | continuar | segue | prossiga | próximo passo | próximo | sua vez | pronto
        | endelea | songa mbele | hatua inayofuata | zamu yako | nimemaliza
        | 继续 | 接着 | 接着做 | 下一步 | 往下 | 到你了 | 好了
        | 続けて | 続ける | 続けてください | つづけて | 次 | 次へ | 次の手順 | どうぞ続けて | できた""",
    "wait": """wait | wait a moment | wait a minute | wait a second | hold on | hang on | hold it | pause | one moment | just a moment | one second | not yet
        | warte | warte mal | warten | moment | einen moment | moment mal | kurz warten | pause | noch nicht | augenblick
        | espera | espera un momento | un momento | aguarda | pausa | pausar | todavía no
        | attends | attends un peu | attendez | un instant | une seconde | un moment | pause | pas encore
        | espere | espera aí | um momento | aguarde | só um momento | pausar | ainda não
        | subiri | ngoja | ngoja kidogo | sitisha | bado
        | 等等 | 等一下 | 等一等 | 稍等 | 暂停 | 先别
        | 待って | ちょっと待って | 待ってください | 一時停止 | まだ | ストップして待って""",
    "stop": """stop | stop hands | hands stop | stop it | stop that | stop now | stop working | halt | cancel | abort | enough | quit | that's enough
        | stopp | halt | stop hands | hör auf | aufhören | abbrechen | schluss | genug | anhalten
        | para | parar | detente | deténte | alto | basta | cancela | cancelar | detener
        | arrête | arrete | arrêtez | arrêter | stoppe | annule | annuler | ça suffit | assez
        | pare | pára | parar | chega | cancele | cancelar
        | simama | acha | simamisha | ghairi | inatosha
        | 停 | 停止 | 停下 | 停下来 | 别动了 | 取消 | 够了
        | 止めて | 止まって | やめて | ストップ | 中止 | 停止 | キャンセル | もういい""",
    "yes": """yes | yes please | yeah | yep | sure | ok | okay | do it | send it | send | go ahead | confirm | yes, send it | yes, do it | please do
        | ja | ja bitte | jawohl | klar | mach das | mach es | senden | abschicken | bestätigen
        | sí | si | sí, por favor | claro | vale | hazlo | envíalo | confirmar | de acuerdo
        | oui | oui s'il te plaît | d'accord | vas-y | fais-le | envoie | envoie-le | confirmer
        | sim | sim, por favor | claro | faça | envia | envie | confirmar | pode enviar
        | ndiyo | ndio | sawa | fanya | tuma | thibitisha
        | 是 | 是的 | 好 | 好的 | 可以 | 行 | 发送 | 确认 | 发吧
        | はい | ええ | うん | お願いします | お願い | いいよ | いいです | 送って | 送信して | 確認""",
    "no": """no | no thanks | nope | don't | do not | never mind | not that | no, stop | no, don't
        | nein | nein danke | nicht | lass das | lass es | nein, nicht | doch nicht
        | no, gracias | no lo hagas | déjalo | mejor no
        | non | non merci | ne le fais pas | laisse | laisse tomber | surtout pas
        | não | não, obrigado | não, obrigada | não faça | deixa | deixa pra lá
        | hapana | la | usifanye | acha tu
        | 不 | 不要 | 不行 | 别 | 不用 | 算了 | 否
        | いいえ | いや | だめ | ダメ | やめておく | しないで | 違う""",
}


def plain(words: str) -> str:
    """Lower case, one spelling of the apostrophe, no closing marks, one space between words."""
    s = unicodedata.normalize("NFC", str(words)).casefold().replace("’", "'")
    s = re.sub(r"^[\s¡¿]+|[\s.!?…。！？、,]+$", "", s)
    return re.sub(r"\s+", " ", s)


SETS = {k: {plain(p) for p in v.split("|") if p.strip()} for k, v in PHRASES.items()}
# What Hands is called, said before or after the phrase: "Hands, go on".
NAME = re.compile(r"^(?:(?:hey |ok |okay )?hands?[\s,:]+)|(?:[\s,]+hands?)$")


def kind(words: str, asked: bool = False) -> str:
    """"go", "wait", "stop", or "" for anything else. With `asked` (a question is open), "yes" and "no" too, and a
    word that means both to go on and yes ("go ahead") is the yes it answers."""
    s = plain(words)
    if s not in SETS["stop"]:
        s = NAME.sub("", s) or s
    for k in (("yes", "no", "stop", "wait", "go") if asked else ("stop", "wait", "go")):
        if s in SETS[k]:
            return k
    return ""
