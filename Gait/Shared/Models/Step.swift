//
//  Step.swift
//  Gait Pro
//
//  Created by kai on 2024/05/09.
//

import Foundation

struct Step: Identifiable {
    let id = UUID()
    let count: Int
    let date: Date
}
