//
//  View+GestureRecognizers.swift
//  SwiftUI Toolbox
//
//  Created by Stevo on 12/2/26.
//  Copyright © 2026 Stevo Brock. All rights reserved.
//

import SwiftUI
import UIKit

//----------------------------------------------------------------------------------------------------------------------
// MARK: PanAndPinchGestureRecognizersView
fileprivate class PanAndPinchGestureRecognizersView : UIView, UIGestureRecognizerDelegate {

	// MARK: Properties
			var	changedProc :(_ translation :CGSize, _ scale :CGFloat, _ location :CGPoint) -> Void = { _, _, _ in }
			var	endedProc :() -> Void = {}

	private	let	panGestureRecognizer = UIPanGestureRecognizer()
	private	let	pinchGestureRecognizer = UIPinchGestureRecognizer()

	private	var	location = CGPoint.zero
	private	var	endedPinchesScale :CGFloat = 1.0

	// MARK: Lifecycle methods
	//------------------------------------------------------------------------------------------------------------------
	override init(frame :CGRect) {
		// Do super
		super.init(frame: frame)

		// Turn off user enteraction
		self.isUserInteractionEnabled = false

		// Setup gesture recognizers
		self.panGestureRecognizer.addTarget(self, action: #selector(self.update(_:)))
		self.panGestureRecognizer.cancelsTouchesInView = false
		self.panGestureRecognizer.delegate = self
		self.panGestureRecognizer.maximumNumberOfTouches = 2

		self.pinchGestureRecognizer.addTarget(self, action: #selector(self.update(_:)))
		self.pinchGestureRecognizer.cancelsTouchesInView = false
		self.pinchGestureRecognizer.delegate = self
	}

	//------------------------------------------------------------------------------------------------------------------
	required init?(coder :NSCoder) { fatalError("init(coder:) has not been implemented") }

	// MARK: UIView methods
	//------------------------------------------------------------------------------------------------------------------
	override func willMove(toWindow newWindow :UIWindow?) {
		// Detach from the current host
		self.panGestureRecognizer.view?.removeGestureRecognizer(self.panGestureRecognizer)
		self.pinchGestureRecognizer.view?.removeGestureRecognizer(self.pinchGestureRecognizer)
	}

	//------------------------------------------------------------------------------------------------------------------
	override func didMoveToWindow() {
		// Attach to the hosting view
		var	hostView = self.superview
		while (hostView != nil) && !(hostView!.next is UIViewController) { hostView = hostView!.superview }

		hostView?.addGestureRecognizer(self.panGestureRecognizer)
		hostView?.addGestureRecognizer(self.pinchGestureRecognizer)
	}

	// MARK: UIGestureRecognizerDelegate methods
	//------------------------------------------------------------------------------------------------------------------
	func gestureRecognizer(_ gestureRecognizer :UIGestureRecognizer, shouldReceive touch :UITouch) -> Bool {
		// Only touches inside this view
		self.bounds.contains(touch.location(in: self))
	}

	//------------------------------------------------------------------------------------------------------------------
	func gestureRecognizer(_ gestureRecognizer :UIGestureRecognizer,
			shouldRecognizeSimultaneouslyWith otherGestureRecognizer :UIGestureRecognizer) -> Bool { true }

	// MARK: Private methods
	//------------------------------------------------------------------------------------------------------------------
	@objc private func update(_ gestureRecognizer :UIGestureRecognizer) {
		// Setup
		let	isPanning =
					(self.panGestureRecognizer.state == .began) || (self.panGestureRecognizer.state == .changed)
		let	isPinching =
					(self.pinchGestureRecognizer.state == .began) || (self.pinchGestureRecognizer.state == .changed)

		// Check state
		if (gestureRecognizer.state == .began) && !(isPanning && isPinching) {
			// First gesture recognizer to begin
			self.location = gestureRecognizer.location(in: self)
			self.endedPinchesScale = 1.0
		} else if (gestureRecognizer === self.pinchGestureRecognizer) && !isPinching {
			// Pinch ended while still panning, so keep its scale
			self.endedPinchesScale *= self.pinchGestureRecognizer.scale
		}

		// Report
		if isPanning || isPinching {
			// Changed
			self.changedProc(
					isPanning ?
							CGSize(width: self.panGestureRecognizer.translation(in: self).x,
									height: self.panGestureRecognizer.translation(in: self).y) :
							.zero,
					self.endedPinchesScale * (isPinching ? self.pinchGestureRecognizer.scale : 1.0), self.location)
		} else {
			// Ended
			self.endedProc()
		}
	}
}

//----------------------------------------------------------------------------------------------------------------------
// MARK: - PanAndPinchGestureRecognizersViewRepresentable
fileprivate struct PanAndPinchGestureRecognizersViewRepresentable : UIViewRepresentable {

	// MARK: Properties
	let	changedProc :(_ translation :CGSize, _ scale :CGFloat, _ location :CGPoint) -> Void
	let	endedProc :() -> Void

	// MARK: UIViewRepresentable methods
	//------------------------------------------------------------------------------------------------------------------
	func makeUIView(context :Context) -> PanAndPinchGestureRecognizersView { PanAndPinchGestureRecognizersView() }

	//------------------------------------------------------------------------------------------------------------------
	func updateUIView(_ uiView :PanAndPinchGestureRecognizersView, context :Context) {
		// Update
		uiView.changedProc = self.changedProc
		uiView.endedProc = self.endedProc
	}
}

//----------------------------------------------------------------------------------------------------------------------
// MARK: - View extension
extension View {

	// MARK: Modifier methods
	//------------------------------------------------------------------------------------------------------------------
	/// Adds UIKit pan (1 or 2 touches) and pinch gesture recognizers that run together, and alongside the view's
	///	SwiftUI gestures.
	/// - Parameters:
	///   - changedProc: Called as the gesture changes with the translation of the touches' midpoint, the pinch scale
	///		(1.0 without a pinch), and the midpoint's location when the gesture began; all in this view's coordinates.
	///   - endedProc: Called when the gesture ends or is cancelled.
	/// - Returns: The modified `View`.
	public func panAndPinchGestureRecognizers(
			changedProc :@escaping (_ translation :CGSize, _ scale :CGFloat, _ location :CGPoint) -> Void,
			endedProc :@escaping () -> Void) -> some View {
		// Add
		self.background(PanAndPinchGestureRecognizersViewRepresentable(changedProc: changedProc, endedProc: endedProc))
	}
}
