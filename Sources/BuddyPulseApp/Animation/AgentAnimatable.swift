import AppKit
import BPShared

/// Protocol for agent state animations.
protocol AgentAnimatable: NSView {
    func animate(state: AgentState)
    func stopAnimation()
}
