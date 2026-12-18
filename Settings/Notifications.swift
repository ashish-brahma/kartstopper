//
//  Notifications.swift
//  KartStopper
//
//  Created by Ashish Brahma on 18/12/26.
//
//  A class that configures user notifications.

import UserNotifications
internal import Combine

class NotificationsModel: ObservableObject {
    init() { }
    
    private func requestUsageAuthorization() {
        // Ask permission to use notification
    }
    
    func scheduleEditAmountReminders() {
        // Schedule a recurring notification locally
    }
    
    func cancelEditAmountReminders() {
        // Cancel all scheduled requests
    }
}
