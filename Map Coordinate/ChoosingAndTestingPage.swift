//
//  ChoosingAndTestingPage.swift
//  Map Coordinate
//
//  Created by Aland Kawa Ali on 08/09/2025.
//

import SwiftUI
import CoreLocation

struct ChoosingAndTestingPage: View {
    @StateObject var locationModel = LocationModel()
    @StateObject var locationManager = LocationManager()
    
    @State private var showingAlert = false
    @State private var alertMessage = ""
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                
                if let coordinate = locationModel.selectedCoordinate {
                    Text("Your Location: \(coordinate.latitude), \(coordinate.longitude)")
                        .font(.headline)
                    
                    Text("Circle Radius: \(String(format: "%.0f", locationModel.circleRadius)) meters")
                        .font(.headline)
                        .foregroundColor(.blue)
                } else {
                    Text("Your Location: Not Selected")
                        .font(.headline)
                    
                    Text("Your Location Circle: Not Selected")
                        .font(.headline)
                        .foregroundColor(.gray)
                }
                
                // Navigate to map page
                NavigationLink(destination: ContentView().environmentObject(locationModel)) {
                    Text("Go to Map")
                        .font(.headline)
                        .foregroundColor(.white)
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(Color.blue)
                        .cornerRadius(12)
                }
                .padding()
                
                // Test Location Button
                Button(action: testDeviceLocation) {
                    Text("Test Location")
                        .font(.headline)
                        .foregroundColor(.white)
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(Color.green)
                        .cornerRadius(12)
                }
                .padding()
                
            }
            .padding()
            .navigationTitle("Map Coordination")
            .alert(isPresented: $showingAlert) {
                Alert(title: Text(alertMessage), message: nil, dismissButton: .default(Text("OK")))
            }
        }
    }
    
    func testDeviceLocation() {
        guard let circleCoordinate = locationModel.selectedCoordinate else {
            alertMessage = "No location selected"
            showingAlert = true
            return
        }
        
        guard let deviceLocation = locationManager.currentLocation else {
            alertMessage = "Device location not available"
            showingAlert = true
            return
        }
        
        let circleCenter = CLLocation(latitude: circleCoordinate.latitude, longitude: circleCoordinate.longitude)
        let distance = circleCenter.distance(from: deviceLocation)
        
        let circleRadius = locationModel.circleRadius // dynamic
        
        if distance <= circleRadius {
            alertMessage = "Device is inside the circle (Not Restricted)"
        } else {
            alertMessage = "Device is outside the circle (Restricted Access)"
        }
        
        showingAlert = true
    }
}



#Preview {
    ChoosingAndTestingPage()
}
