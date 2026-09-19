//
//  CurrentStep.swift
//  Gait Pro
//
//  Created by kai on 2024/05/15.
//

import Foundation
struct CurrentStep: Identifiable {
    let id = UUID()
    let count: Int
    let date: Date
    let distance: Double
    let pace: Double
    let floorUp: Double
    let floorDown: Double
    let cadence: Double
}
