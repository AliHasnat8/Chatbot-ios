//
//  SwipeBackGesture.swift
//  Lumi
//
//  Every pushed screen hides the system navigation bar and draws its own back
//  button. Hiding the system back button also disables UIKit's edge-swipe to
//  go back; re-enabling the recognizer here restores it app-wide.
//

import UIKit

extension UINavigationController: @retroactive UIGestureRecognizerDelegate {

    override open func viewDidLoad() {
        super.viewDidLoad()
        interactivePopGestureRecognizer?.delegate = self
    }

    /// Only allow the swipe when there is a screen to go back to — at the
    /// root it would freeze the navigation controller.
    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        viewControllers.count > 1
    }
}
