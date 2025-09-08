//
//  LocationModel.swift
//  Map Coordinate
//
//  Created by Aland Kawa Ali on 08/09/2025.
//

import Foundation
import CoreLocation

class LocationModel: ObservableObject {
    @Published var selectedCoordinate: CLLocationCoordinate2D?
    @Published var circleRadius: CLLocationDistance = 500
    @Published var hasCenteredOnce: Bool = false
}


