// Prints the public half of the update key: echo "$UPDATE_KEY" | swift public_key.swift
import CryptoKit
import Foundation

guard let line = readLine(), let seed = Data(base64Encoded: line.trimmingCharacters(in: .whitespaces)),
      let key = try? Curve25519.Signing.PrivateKey(rawRepresentation: seed) else {
    FileHandle.standardError.write(Data("The update key is not valid.\n".utf8))
    exit(1)
}
print(key.publicKey.rawRepresentation.base64EncodedString())
