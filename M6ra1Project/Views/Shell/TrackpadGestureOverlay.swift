//
//  TrackpadGestureOverlay.swift
//  M6ra1Project
//
//  Created by M6RA1 on 31/12/2026.
//
import SwiftUI
import AppKit

/// Capture le pincement Trackpad (MagnificationGesture) pour synchroniser le zoom global (50 % - 200 %).
struct TrackpadPinchZoomModifier: ViewModifier {
    @Binding var zoomPercent: Double
    @State private var pinchBaseZoom: Double? = nil

    func body(content: Content) -> some View {
        content
            .simultaneousGesture(
                MagnificationGesture()
                    .onChanged { value in
                        let base = pinchBaseZoom ?? zoomPercent
                        if pinchBaseZoom == nil { pinchBaseZoom = zoomPercent }
                        let next = (base * value).clamped(to: 50...200)
                        zoomPercent = (next / 5).rounded() * 5
                    }
                    .onEnded { _ in
                        pinchBaseZoom = nil
                    }
            )
    }
}

private extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}

extension View {
    func trackpadZoom(zoomPercent: Binding<Double>) -> some View {
        modifier(TrackpadPinchZoomModifier(zoomPercent: zoomPercent))
    }
}
