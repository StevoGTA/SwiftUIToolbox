//
//  View+GestureRecognizers.swift
//  SwiftUI Toolbox
//
//  Created by Stevo on 12/2/26.
//  Copyright © 2026 Stevo Brock. All rights reserved.
//

import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

//----------------------------------------------------------------------------------------------------------------------
// MARK: GestureRecognizers
public struct GestureRecognizers : OptionSet {

	// MARK: Properties
	static	public	let	pan = GestureRecognizers(rawValue: 1 << 0)
	static	public	let	pinch = GestureRecognizers(rawValue: 1 << 1)
	static	public	let	rotation = GestureRecognizers(rawValue: 1 << 2)
	static	public	let	tap = GestureRecognizers(rawValue: 1 << 3)

			public	let	rawValue :Int

	// MARK: Lifecycle methods
	//------------------------------------------------------------------------------------------------------------------
	public init(rawValue :Int) { self.rawValue = rawValue }
}

//----------------------------------------------------------------------------------------------------------------------
// MARK: - TouchesGestureRecognizer
fileprivate class TouchesGestureRecognizer : UIGestureRecognizer {

	// MARK: Properties
	var	touchDownProc :() -> Void = {}
	var	touchCountChangedProc :() -> Void = {}
	var	touchUpProc :() -> Void = {}

	var	touches = Set<UITouch>()

	// MARK: UIGestureRecognizer methods
	//------------------------------------------------------------------------------------------------------------------
	override func touchesBegan(_ touches :Set<UITouch>, with event :UIEvent) {
		// Add
		let	isFirst = self.touches.isEmpty
		self.touches.formUnion(touches)

		// Call proc
		if isFirst {
			// First finger down
			self.touchDownProc()
		} else {
			// Another finger down
			self.touchCountChangedProc()
		}
	}

	//------------------------------------------------------------------------------------------------------------------
	override func touchesEnded(_ touches :Set<UITouch>, with event :UIEvent) { self.remove(touches) }

	//------------------------------------------------------------------------------------------------------------------
	override func touchesCancelled(_ touches :Set<UITouch>, with event :UIEvent) { self.remove(touches) }

	// MARK: Instance methods
	//------------------------------------------------------------------------------------------------------------------
	func midpoint(in view :UIView) -> CGPoint {
		// Average the touches' locations
		var	sum = CGPoint.zero
		for touch in self.touches {
			// Add
			sum.x += touch.location(in: view).x
			sum.y += touch.location(in: view).y
		}

		return CGPoint(x: sum.x / CGFloat(self.touches.count), y: sum.y / CGFloat(self.touches.count))
	}

	// MARK: Private methods
	//------------------------------------------------------------------------------------------------------------------
	private func remove(_ touches :Set<UITouch>) {
		// Remove
		self.touches.subtract(touches)

		// Check if last finger up
		if self.touches.isEmpty {
			// Last finger up
			self.state = .failed
			self.touchUpProc()
		} else {
			// A finger up
			self.touchCountChangedProc()
		}
	}
}

//----------------------------------------------------------------------------------------------------------------------
// MARK: - GestureRecognizersView
fileprivate class GestureRecognizersView : UIView, UIGestureRecognizerDelegate {

	// MARK: Properties
			var	touchDownProc :(_ location :CGPoint) -> Void = { _ in }
			var	changedProc :
						(_ location :CGPoint, _ translation :CGSize, _ scale :CGFloat, _ rotation :Angle,
								_ touchCount :Int) -> Void = { _, _, _, _, _ in }
			var	tapProc :(_ location :CGPoint) -> Void = { _ in }
			var	endedProc :() -> Void = {}

	private	let	enabledGestureRecognizers :GestureRecognizers

	private	let	touchesGestureRecognizer = TouchesGestureRecognizer()
	private	let	panGestureRecognizer = UIPanGestureRecognizer()
	private	let	pinchGestureRecognizer = UIPinchGestureRecognizer()
	private	let	rotationGestureRecognizer = UIRotationGestureRecognizer()
	private	let	tapGestureRecognizer = UITapGestureRecognizer()

	private	var	lastLocation = CGPoint.zero
	private	var	lastScale :CGFloat = 1.0
	private	var	lastRotation :CGFloat = 0.0

	// MARK: Lifecycle methods
	//------------------------------------------------------------------------------------------------------------------
	init(enabledGestureRecognizers :GestureRecognizers) {
		// Store
		self.enabledGestureRecognizers = enabledGestureRecognizers

		// Do super
		super.init(frame: .zero)

		// Turn off user interaction
		self.isUserInteractionEnabled = false

		// Setup gesture recognizers (touches still reach the SwiftUI content, without delay)
		self.touchesGestureRecognizer.cancelsTouchesInView = false
		self.touchesGestureRecognizer.delaysTouchesEnded = false
		self.touchesGestureRecognizer.delegate = self
		self.touchesGestureRecognizer.touchDownProc = { [unowned self] in
			// Start
			self.lastLocation = self.touchesGestureRecognizer.midpoint(in: self)
			self.lastScale = 1.0
			self.lastRotation = 0.0

			// Call proc
			self.touchDownProc(self.lastLocation)
		}
		self.touchesGestureRecognizer.touchCountChangedProc = { [unowned self] in
			// Restart from the new midpoint, so a finger down or up doesn't jump
			self.lastLocation = self.touchesGestureRecognizer.midpoint(in: self)
		}
		self.touchesGestureRecognizer.touchUpProc = { [unowned self] in self.endedProc() }

		self.panGestureRecognizer.addTarget(self, action: #selector(self.update(_:)))
		self.panGestureRecognizer.cancelsTouchesInView = false
		self.panGestureRecognizer.delaysTouchesEnded = false
		self.panGestureRecognizer.delegate = self

		self.pinchGestureRecognizer.addTarget(self, action: #selector(self.update(_:)))
		self.pinchGestureRecognizer.cancelsTouchesInView = false
		self.pinchGestureRecognizer.delaysTouchesEnded = false
		self.pinchGestureRecognizer.delegate = self

		self.rotationGestureRecognizer.addTarget(self, action: #selector(self.update(_:)))
		self.rotationGestureRecognizer.cancelsTouchesInView = false
		self.rotationGestureRecognizer.delaysTouchesEnded = false
		self.rotationGestureRecognizer.delegate = self

		self.tapGestureRecognizer.addTarget(self, action: #selector(self.tap(_:)))
		self.tapGestureRecognizer.cancelsTouchesInView = false
		self.tapGestureRecognizer.delaysTouchesEnded = false
		self.tapGestureRecognizer.delegate = self
	}

	//------------------------------------------------------------------------------------------------------------------
	required init?(coder :NSCoder) { fatalError("init(coder:) has not been implemented") }

	// MARK: UIView methods
	//------------------------------------------------------------------------------------------------------------------
	override func willMove(toWindow newWindow :UIWindow?) {
		// Detach from the current host
		self.touchesGestureRecognizer.view?.removeGestureRecognizer(self.touchesGestureRecognizer)
		self.panGestureRecognizer.view?.removeGestureRecognizer(self.panGestureRecognizer)
		self.pinchGestureRecognizer.view?.removeGestureRecognizer(self.pinchGestureRecognizer)
		self.rotationGestureRecognizer.view?.removeGestureRecognizer(self.rotationGestureRecognizer)
		self.tapGestureRecognizer.view?.removeGestureRecognizer(self.tapGestureRecognizer)
	}

	//------------------------------------------------------------------------------------------------------------------
	override func didMoveToWindow() {
		// Attach to the hosting view (the first superview that is a view controller's view), so the SwiftUI content
		//	on top does not block the gesture recognizers
		var	hostView = self.superview
		while (hostView != nil) && !(hostView!.next is UIViewController) { hostView = hostView!.superview }

		hostView?.addGestureRecognizer(self.touchesGestureRecognizer)
		if self.enabledGestureRecognizers.contains(.pan) {
			hostView?.addGestureRecognizer(self.panGestureRecognizer)
		}
		if self.enabledGestureRecognizers.contains(.pinch) {
			hostView?.addGestureRecognizer(self.pinchGestureRecognizer)
		}
		if self.enabledGestureRecognizers.contains(.rotation) {
			hostView?.addGestureRecognizer(self.rotationGestureRecognizer)
		}
		if self.enabledGestureRecognizers.contains(.tap) {
			hostView?.addGestureRecognizer(self.tapGestureRecognizer)
		}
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
		// Check state
		if (gestureRecognizer.state == .began) || (gestureRecognizer.state == .changed) {
			// Setup (a pinch or rotation that is not going reports no change)
			let	isPinching =
						(self.pinchGestureRecognizer.state == .began) ||
								(self.pinchGestureRecognizer.state == .changed)
			let	isRotating =
						(self.rotationGestureRecognizer.state == .began) ||
								(self.rotationGestureRecognizer.state == .changed)
			let	location = self.touchesGestureRecognizer.midpoint(in: self)
			let	scale = isPinching ? self.pinchGestureRecognizer.scale : 1.0
			let	rotation = isRotating ? self.rotationGestureRecognizer.rotation : 0.0

			// Report the changes since the last report
			self.changedProc(location,
					self.enabledGestureRecognizers.contains(.pan) ?
							CGSize(width: location.x - self.lastLocation.x, height: location.y - self.lastLocation.y) :
							.zero,
					scale / self.lastScale, .radians(Double(rotation - self.lastRotation)),
					self.touchesGestureRecognizer.touches.count)

			// Store
			self.lastLocation = location
			self.lastScale = scale
			self.lastRotation = rotation
		} else if gestureRecognizer === self.pinchGestureRecognizer {
			// Pinch ended; the next one starts from no change
			self.lastScale = 1.0
		} else if gestureRecognizer === self.rotationGestureRecognizer {
			// Rotation ended; the next one starts from no change
			self.lastRotation = 0.0
		}
	}

	//------------------------------------------------------------------------------------------------------------------
	@objc private func tap(_ gestureRecognizer :UIGestureRecognizer) {
		// Call proc
		self.tapProc(gestureRecognizer.location(in: self))
	}
}

//----------------------------------------------------------------------------------------------------------------------
// MARK: - GestureRecognizersViewRepresentable
fileprivate struct GestureRecognizersViewRepresentable : UIViewRepresentable {

	// MARK: Properties
	let	enabledGestureRecognizers :GestureRecognizers
	let	touchDownProc :(_ location :CGPoint) -> Void
	let	changedProc :
				(_ location :CGPoint, _ translation :CGSize, _ scale :CGFloat, _ rotation :Angle, _ touchCount :Int) ->
						Void
	let	tapProc :(_ location :CGPoint) -> Void
	let	endedProc :() -> Void

	// MARK: UIViewRepresentable methods
	//------------------------------------------------------------------------------------------------------------------
	func makeUIView(context :Context) -> GestureRecognizersView {
		// Create
		GestureRecognizersView(enabledGestureRecognizers: self.enabledGestureRecognizers)
	}

	//------------------------------------------------------------------------------------------------------------------
	func updateUIView(_ uiView :GestureRecognizersView, context :Context) {
		// Update
		uiView.touchDownProc = self.touchDownProc
		uiView.changedProc = self.changedProc
		uiView.tapProc = self.tapProc
		uiView.endedProc = self.endedProc
	}
}

//----------------------------------------------------------------------------------------------------------------------
// MARK: - View extension
extension View {

	// MARK: Modifier methods
	//------------------------------------------------------------------------------------------------------------------
	/// Adds the given UIKit gesture recognizers, which run together and alongside the view's SwiftUI gestures.
	/// - Parameters:
	///   - gestureRecognizers: The gesture recognizers to add.
	///   - touchDownProc: Called when the first finger touches down, with its location.
	///   - changedProc: Called as the touches move, with the touches' midpoint, and the changes since the last call:
	///		the midpoint's translation (zero when a finger touches down or lifts), the pinch scale (1.0 without a
	///		pinch), and the rotation (zero without a rotation); plus the number of touches.
	///   - tapProc: Called on a tap, with its location.
	///   - endedProc: Called when the last finger lifts.
	///   All locations are in this view's coordinates.
	/// - Returns: The modified `View`.
	public func gestureRecognizers(_ gestureRecognizers :GestureRecognizers,
			touchDownProc :@escaping (_ location :CGPoint) -> Void = { _ in },
			changedProc :
					@escaping (_ location :CGPoint, _ translation :CGSize, _ scale :CGFloat, _ rotation :Angle,
							_ touchCount :Int) -> Void = { _, _, _, _, _ in },
			tapProc :@escaping (_ location :CGPoint) -> Void = { _ in },
			endedProc :@escaping () -> Void = {}) -> some View {
		// Add
		self.background(
				GestureRecognizersViewRepresentable(enabledGestureRecognizers: gestureRecognizers,
						touchDownProc: touchDownProc, changedProc: changedProc, tapProc: tapProc,
						endedProc: endedProc))
	}
}
