// SPDX-License-Identifier: Apache-2.0
/// A declaration containing an exact scalar-key path, header name and primitive kind.
///
/// Construction does not validate these values. Callers constructing declarations
/// directly must ensure the relevant constraints are met; schema preparation
/// and integrations can apply their own checks. HTTP owns value mapping.
public struct HeaderDeclaration: Sendable {
    /// The JSON primitive kind used when a host maps a declared parameter to a header.
    public enum Primitive: String, Sendable { case string, integer, boolean }
    /// The exact scalar-key path identifying the declared value.
    public let path: [ScalarText]
    /// The declared header name; this value is stored without validation here.
    public let name: String
    /// The primitive kind expected for the declared value.
    public let primitive: Primitive
    /// Stores a path, header name and primitive kind.
    ///
    /// This initializer does not validate the supplied declaration. Callers must
    /// ensure relevant constraints are met; other SDK components may also check it.
    ///
    /// - Parameters:
    ///   - path: The exact scalar-key path to the declared value.
    ///   - name: The declared header name.
    ///   - primitive: The expected primitive kind.
    public init(path: [ScalarText], name: String, primitive: Primitive) {
        self.path = path; self.name = name; self.primitive = primitive
    }
}
