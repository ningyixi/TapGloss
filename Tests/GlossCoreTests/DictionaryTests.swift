import Foundation
import GlossCore

func runDictionaryTests() throws {
    let url = URL(fileURLWithPath: ".build/dictionary/gloss.sqlite3")
    let dictionary = try OfflineDictionary(url: url)
    let cases = [
        "hello": "你好", "WORLD": "世界", "Apple": "苹果公司", "apple": "苹果",
        "US": "美国", "us": "我们", "U.S": "美国", "can't": "不能", "we’re": "我们",
        "AI": "人工智能", "deployment": "部署", "API": "接口", "developers": "开发",
        "double-click": "双击", "children": "孩子", "walked": "走", "wrote": "写",
        "ate": "吃", "reading": "阅读", "faster": "更快", "Dictionaries": "词典",
        "reader’s": "读者", "separate": "分开", "delay": "延迟", "curious": "好奇"
    ]
    for (word, expected) in cases {
        let result = dictionary.lookup(word)
        precondition(result?.meaning.contains(expected) == true, "\(word) returned \(String(describing: result))")
    }
    precondition(dictionary.lookup("apple")?.meaning.contains("公司") == false)
    precondition(dictionary.lookup("ran")?.headword == "run")
    precondition(dictionary.lookup("went")?.headword == "go")
    precondition(dictionary.lookup("xqzvnotarealword") == nil)
    precondition(dictionary.lookup("a' OR 1=1") == nil)
    precondition(dictionary.lookup("") == nil)
    let missing = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    precondition((try? OfflineDictionary(url: missing)) == nil)
    precondition(!FileManager.default.fileExists(atPath: missing.path))
    print("Offline dictionary checks passed.")
}
