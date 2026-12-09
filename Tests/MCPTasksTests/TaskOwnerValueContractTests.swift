// SPDX-License-Identifier: Apache-2.0
import Foundation
import Testing
import MCPProtocol
import MCPServer
import MCPTasks

@Suite struct TaskOwnerValueContractCases {
    @Test(arguments: [0,1,2])
    func valueIdentityAndCodableMatchPrincipal(field:Int) throws {
        // Synthetic value semantics only, matching the existing ScalarText
        // contract. No production credential or remote runtime fixture.
        var left = ["issuer","subject","resource"], right = left
        left[field] = "\u{00e9}"
        right[field] = "e\u{0301}"
        func owner(_ fields:[String]) -> TaskOwner {
            TaskOwner(VerifiedPrincipal(subject:ScalarText(fields[1]),
                issuer:ScalarText(fields[0]),resource:ScalarText(fields[2]),scopes:[]))
        }
        let first = owner(left), second = owner(right)
        #expect((first == second) == (ScalarText(left[field]) == ScalarText(right[field])))
        #expect(Set([first,second]).count == 2)
        let restored = try JSONDecoder().decode(TaskOwner.self,from:JSONEncoder().encode(first))
        #expect(restored == first)
        #expect(Set([restored,first]).count == 1)
        #expect(restored.subject.utf8.elementsEqual(first.subject.utf8))
        #expect(restored.issuer.utf8.elementsEqual(first.issuer.utf8))
        #expect(restored.resource.utf8.elementsEqual(first.resource.utf8))
    }
}
