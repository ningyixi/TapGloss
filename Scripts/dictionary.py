#!/usr/bin/env python3
"""Build the offline English–Simplified Chinese database using only Python's standard library."""

import csv
import hashlib
import re
import sqlite3
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CACHE = ROOT / ".build/dictionary"
OUTPUT = CACHE / "gloss.sqlite3"
REVISION = "39cfb9672c0906b63569e0453c2e6abfb9ab182a"
URL = f"https://raw.githubusercontent.com/skywind3000/ECDICT/{REVISION}/ecdict.csv"
SHA256 = "d1ecbdf9ee2b920afb6f430ca6b6bb9f559588cf0dff86e04bd255f9390843cc"


def digest(file):
    checksum = hashlib.sha256()
    with file.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            checksum.update(chunk)
    return checksum.hexdigest()


def source(tmp):
    path = CACHE / "ecdict.csv"
    if not path.exists() or digest(path) != SHA256:
        downloaded = tmp / path.name
        print("Downloading ECDICT (66 MB)…", flush=True)
        subprocess.run(["curl", "-fLSs", "--retry", "3", "--connect-timeout", "20",
                        "--max-time", "300", "-o", str(downloaded), URL], check=True)
        if digest(downloaded) != SHA256:
            raise ValueError("ECDICT checksum mismatch")
        downloaded.replace(path)
    return path


WORD = re.compile(r"[A-Za-z]+(?:[-'.][A-Za-z]+)*")
HAN = re.compile(r"[\u3400-\u9fff]")
PREFIX = re.compile(r"^(?:[a-z]{1,7}\.\s*)+")
LABEL = re.compile(r"^\[[^]]{1,12}\]\s*")
FORM = re.compile(r"^([a-zA-Z-]+)的(?:过去|现在|第三人称|复数|比较|最高)")
PAREN_FORM = re.compile(r"[（(][^()（）]*(?:分词|过去式|复数|比较级|最高级|单数)[^()（）]*[）)]")
SEPARATOR = re.compile(r"[,，;；]\s*(?![^()（）]*[)）])")


def meaning(raw):
    """Prefer general senses. Use domain glosses only when there's no everyday sense."""
    general, technical = [], []
    for line in raw.replace(r"\r", "").split(r"\n"):
        line = PREFIX.sub("", line.strip())
        if not line or FORM.match(line):
            continue
        target = technical if line.startswith("[") else general
        line = PAREN_FORM.sub("", LABEL.sub("", line)).replace("...", "…")
        if HAN.search(line):
            target.append(line)

    # Keep room for different senses of words that have multiple parts of speech.
    groups = general or technical
    parts, seen = [], set()
    for group in groups[:3]:
        items = []
        for token in SEPARATOR.split(group):
            token = token.strip(" 。，；")
            if token not in seen and HAN.search(token):
                seen.add(token)
                items.append(token)
                if len(items) >= (4 if len(groups) == 1 else 2):
                    break
        if items:
            parts.append("，".join(items))
    return "；".join(parts)


# A small editorial supplement for modern technical terms, ambiguous capitalization
# and high-frequency senses buried behind dated or highly specialized definitions.
SUPPLEMENT = {
    "as": "作为；像…一样；当…时；因为", "in": "在…里；在…期间；用…方式",
    "great": "很棒的，极好的；伟大的；重大的", "simple": "简单的，简明的；朴素的",
    "important": "重要的；有影响力的", "allow": "允许，准许；使有可能；留出",
    "issue": "问题，议题；发行，发布；期号", "live": "生活，居住；活的；实时的，现场直播的",
    "curiosity": "好奇心，求知欲；新奇的事物", "discovery": "发现；新发现的事物",
    "available": "可用的，可获得的；有空的", "availability": "可用性；供应情况；空闲时间",
    "local": "本地的，当地的；局部的；当地人", "image": "图像，图片；形象；镜像",
    "configuration": "配置，设置；布局，结构", "enable": "启用，开启；使能够",
    "disable": "禁用，停用；使失去能力", "button": "按钮，按键；纽扣",
    "gloss": "注释，简短释义；光泽；掩饰", "ID": "身份标识，编号；身份证件",
    "a": "一个；一名（不定冠词）", "the": "这，那；特指某人或某物（定冠词）",
    "we're": "我们是；我们正在", "it's": "它是；它已经", "that's": "那是；也就是说",
    "we've": "我们已经", "they'd": "他们会；他们已经", "they're": "他们是；他们正在",
    "we'll": "我们将会", "let's": "让我们…吧", "don't": "不；不要", "didn't": "没有；未曾",
    "isn't": "不是；并非", "couldn't": "不能；无法", "wouldn't": "不会；不愿意",
    "hasn't": "尚未；没有", "haven't": "尚未；没有", "hadn't": "当时还没有；未曾",
    "won't": "不会；不愿意", "doesn't": "不；并不", "aren't": "不是；并非",
    "am": "是（用于 I）", "be": "是；存在；处于", "can": "能，可以；罐头",
    "may": "可能；可以；五月", "might": "可能，也许；力量", "will": "将要；愿意；意志，遗嘱",
    "still": "仍然，依旧；静止的", "even": "甚至，即使；均匀的；偶数的",
    "mean": "意思是；意味着；刻薄的；平均值", "good": "好的，优良的；好处",
    "well": "好，顺利地；健康的；井", "make": "制作，创造；使得，促成",
    "go": "去，走；进行；变成", "get": "得到，获得；变得；到达；理解",
    "give": "给，给予；提供；让步", "like": "喜欢；像，如同；相似的",
    "see": "看见；查看；理解；拜访", "saw": "看见（see 的过去式）；锯子；锯开",
    "think": "认为；思考，考虑；想起", "thought": "想法，思想；思考，认为",
    "run": "跑，奔跑；运行，运转；经营", "running": "跑步；运行中；连续的",
    "faster": "更快的；更快地", "fastest": "最快的；最快地",
    "left": "左边；离开，留下；剩余的", "right": "右边；正确的；权利",
    "found": "发现，找到；建立，创立", "born": "出生的；天生的", "said": "说，表示；上述的",
    "being": "存在；生物；正在", "bit": "一点儿，少量；比特，位；咬", "latest": "最新的；最近的",
    "given": "给定的，指定的；考虑到", "child": "孩子，儿童；子女", "word": "单词，词语；话语，消息",
    "quick": "快的，迅速的；敏捷的", "significant": "重要的；显著的；意味深长的",
    "intuitive": "直观的，易懂的；凭直觉的", "resilience": "韧性；恢复力；适应力",
    "serendipity": "意外的美好发现；机缘巧合", "ubiquitous": "无处不在的；普遍存在的",
    "sustainable": "可持续的；能维持的", "sustainability": "可持续性", "article": "文章；条款；物品；冠词",
    "apple": "苹果", "Apple": "苹果；苹果公司", "hello": "你好；喂（打招呼）",
    "world": "世界，地球；领域", "mouse": "老鼠；鼠标", "separate": "分开，分离；单独的，独立的",
    "delay": "延迟，推迟；耽搁", "instant": "立即的，即时的；瞬间",
    "US": "美国", "IT": "信息技术", "AI": "人工智能", "ai": "人工智能",
    "llm": "大语言模型；法学硕士", "llms": "大语言模型（复数）",
    "api": "应用程序编程接口", "APIs": "应用程序编程接口（复数）",
    "RAM": "随机存取存储器，内存", "sql": "结构化查询语言", "json": "一种轻量级数据交换格式",
    "github": "代码托管与协作平台", "macos": "苹果电脑操作系统", "Mac": "苹果电脑",
    "Python": "一种编程语言；蟒蛇", "swift": "迅速的，敏捷的；雨燕",
    "Swift": "一种编程语言；迅速的，敏捷的", "Docker": "容器化应用平台",
    "windows": "窗户；窗口", "Windows": "微软操作系统；窗口",
    "accessibility": "辅助功能，无障碍；可访问性", "accessible": "可访问的；易理解的；无障碍的",
    "authentication": "身份验证；鉴定", "authorization": "授权，许可；批准",
    "architecture": "架构，体系结构；建筑学，建筑风格", "implementation": "实现；实施，执行",
    "configure": "配置，设置；使成形", "deployment": "部署；调配", "deploy": "部署；展开，调动",
    "click": "点击，单击；咔哒声；突然明白", "screen": "屏幕，银幕；筛选；放映",
    "default": "默认值；默认的；违约，拖欠", "cache": "缓存；贮藏，隐藏",
    "constructor": "构造函数；建造者", "permission": "权限；许可，允许",
    "settings": "设置，配置；环境", "setting": "设置；环境，背景", "email": "电子邮件",
    "app": "应用程序", "apps": "应用程序（复数）", "application": "应用程序；申请；应用",
    "browser": "浏览器；浏览者", "software": "软件", "database": "数据库",
    "frontend": "前端", "backend": "后端", "debug": "调试，排查程序错误",
    "repository": "代码仓库；存储库，资料库", "framework": "框架；体系，结构",
    "plugin": "插件", "prompt": "提示，提示词；促使；迅速的", "token": "令牌；词元；象征，代币",
    "inference": "推理，推断；推论", "embedding": "嵌入；向量表示",
    "cloud": "云，云层；云端", "server": "服务器；服务员", "client": "客户，委托人；客户端",
    "user": "用户，使用者", "feature": "特点，特征；功能；以…为特色",
    "function": "功能，作用；函数；运作", "code": "代码；密码；法规；编码",
    "bug": "程序错误，缺陷；小虫", "developer": "开发者，开发人员；开发商",
    "translation": "翻译，译文；转化；平移", "translate": "翻译；转化，转换",
    "language": "语言；编程语言；表达方式", "selection": "选择，挑选；选中的内容",
    "machine-learning": "机器学习", "generative": "生成式的；有生成能力的", "intelligence": "智能，智力；情报",
    "translated": "已翻译的；译文", "clicking": "点击，单击；咔哒声", "double-clicks": "双击",
    "programming": "编程；节目编排", "coding": "编程；编码", "development": "发展；开发；进展",
    "interface": "界面；接口；交界面", "ui": "用户界面", "ux": "用户体验", "native": "原生的；本地的；母语的",
    "scalable": "可扩展的；可伸缩的", "scalability": "可扩展性；可伸缩性", "performance": "表现；性能；演出",
    "thread": "线程；话题串；线，线索", "process": "过程，流程；进程；处理", "object": "对象；物体；反对",
    "queue": "队列；排队", "query": "查询；疑问；询问", "latency": "延迟，等待时间；潜伏期",
    "login": "登录", "logout": "退出登录", "account": "账户；描述，解释；占比",
    "online": "在线的；联网的", "offline": "离线的；未联网的", "web": "网络，万维网；蜘蛛网",
    "internet": "互联网，因特网", "startup": "初创公司；启动", "popup": "弹窗；弹出的",
    "popover": "浮窗，弹出面板；烤松饼", "hover": "悬停；盘旋；徘徊", "clipboard": "剪贴板；写字板",
    "copy": "复制，拷贝；副本；抄写", "remove": "移除，删除；脱去", "create": "创建，创造；产生",
    "navigate": "导航，浏览；航行", "build": "构建，建立；建造；体格", "migration": "迁移；移民；迁徙",
    "commit": "提交；承诺，投入；犯（罪）", "branch": "分支；树枝；分部", "merge": "合并，融合",
    "git": "一种分布式版本控制系统", "markdown": "一种轻量级标记语言；降价",
    "javascript": "一种脚本编程语言", "typescript": "一种带静态类型的编程语言；打字稿",
    "java": "一种编程语言；爪哇岛", "kotlin": "一种编程语言", "Rust": "一种编程语言；铁锈",
    "android": "安卓系统；仿人机器人", "ebooks": "电子书（复数）",
    "privacy": "隐私；独处", "highlight": "突出，强调；高亮显示；亮点",
}


def build(db, path):
    db.execute("CREATE TABLE words (token TEXT PRIMARY KEY, headword TEXT NOT NULL, "
               "meaning TEXT NOT NULL) WITHOUT ROWID")
    aliases, inflections = {}, {}
    with path.open(encoding="utf-8", newline="") as stream:
        rows = csv.reader(stream)
        next(rows)
        for row in rows:
            word, raw, exchange = row[0], row[3], row[10]
            if word.endswith(".") and word.count(".") > 1:
                word = word[:-1]  # e.g. U.S. after EnglishWord.clean
            if not WORD.fullmatch(word):
                continue
            token = word.lower()
            forms = dict(item.split(":", 1) for item in exchange.split("/") if ":" in item)
            for tag in "pdi3srt":
                other = forms.get(tag, "").lower()
                if other != token and WORD.fullmatch(other):
                    inflections[other] = token
            reference = FORM.match(raw)
            lemma = (forms.get("0") or (reference[1] if reference else "")).lower()
            if lemma and token != lemma:
                # A frequent form often has an independent meaning ("ground", "left").
                # Keep it unless the whole definition is just a grammar reference.
                if reference or (row[9] in ("", "0") and forms.get("1") not in ("r", "t")):
                    aliases[token] = lemma
            gloss = meaning(raw)
            if gloss:
                db.execute("INSERT OR IGNORE INTO words VALUES (?,?,?)", (token, word, gloss))

    # Insert inflections pointing directly to a usable meaning at build time.
    # Preserve standalone senses such as 'best' and 'reading' and explicit edits.
    db.executemany("INSERT OR REPLACE INTO words VALUES (?,?,?)",
                   ((key, key, text) for key, text in SUPPLEMENT.items()))
    for variants, action in [(aliases, "REPLACE"), (inflections, "IGNORE")]:
        db.executemany(f"INSERT OR {action} INTO words SELECT ?, headword, meaning "
                       "FROM words WHERE token = ?",
                       ((token, lemma) for token, lemma in variants.items() if token not in SUPPLEMENT))


def main():
    CACHE.mkdir(parents=True, exist_ok=True)
    stamp = digest(Path(__file__))
    marker = CACHE / "build.sha256"
    if OUTPUT.exists() and marker.exists() and marker.read_text() == stamp:
        return
    with tempfile.TemporaryDirectory(dir=CACHE) as directory:
        tmp = Path(directory)
        path = source(tmp)
        print("Building offline dictionary…", flush=True)
        database = tmp / OUTPUT.name
        db = sqlite3.connect(database)
        try:
            with db:
                build(db, path)
            count = db.execute("SELECT count(*) FROM words").fetchone()[0]
            if count < 300_000 or db.execute("PRAGMA quick_check").fetchone()[0] != "ok":
                raise ValueError("Incomplete dictionary")
        finally:
            db.close()
        database.replace(OUTPUT)
        marker.write_text(stamp)
        print(f"Indexed {count:,} forms in {OUTPUT.name}")


if __name__ == "__main__":
    main()
