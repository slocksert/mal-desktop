import Foundation
import Testing

func fixture(_ name: String, ext: String = "json") throws -> Data {
    let url = try #require(Bundle.module.url(forResource: name, withExtension: ext))
    return try Data(contentsOf: url)
}
