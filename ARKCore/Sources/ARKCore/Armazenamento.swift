import Foundation

public protocol Armazenamento: Sendable {
    func ler(_ nome: String) throws -> Data?
    func gravar(_ nome: String, _ dados: Data) throws
}

/// Arquivos num diretório; grava de forma atômica e cria o diretório se faltar.
public struct ArquivoArmazenamento: Armazenamento {
    private let diretorio: URL

    public init(diretorio: URL) { self.diretorio = diretorio }

    public func ler(_ nome: String) throws -> Data? {
        let url = diretorio.appendingPathComponent(nome)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try Data(contentsOf: url)
    }

    public func gravar(_ nome: String, _ dados: Data) throws {
        try FileManager.default.createDirectory(at: diretorio, withIntermediateDirectories: true)
        try dados.write(to: diretorio.appendingPathComponent(nome), options: .atomic)
    }
}

public final class MemoriaArmazenamento: Armazenamento, @unchecked Sendable {
    private let trava = NSLock()
    private var arquivos: [String: Data] = [:]

    public init() {}

    public func ler(_ nome: String) throws -> Data? {
        trava.lock(); defer { trava.unlock() }
        return arquivos[nome]
    }

    public func gravar(_ nome: String, _ dados: Data) throws {
        trava.lock(); defer { trava.unlock() }
        arquivos[nome] = dados
    }
}
