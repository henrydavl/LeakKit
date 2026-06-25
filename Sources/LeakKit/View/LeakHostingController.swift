//
//  LeakHostingController.swift
//  LeakKit
//
//  Usage (modal):
//      let vc = LeakHostingController(reports: LeakKit.shared.reports())
//      present(vc, animated: true)
//

import SwiftUI
import UIKit

public final class LeakHostingController: UIHostingController<LeakListView> {

    public init(reports: [LeakReport]) {
        weak var holder: LeakHostingController?
        super.init(rootView: LeakListView(reports: reports, onClose: { holder?.close() }))
        holder = self
        // `.overFullScreen` so presenting over a sheet doesn't tear down the
        // presenter underneath.
        modalPresentationStyle = .overFullScreen
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func close() {
        if let navigationController, navigationController.viewControllers.first !== self {
            navigationController.popViewController(animated: true)
        } else {
            dismiss(animated: true)
        }
    }
}
