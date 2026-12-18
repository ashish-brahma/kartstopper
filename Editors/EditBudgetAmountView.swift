//
//  EditBudgetAmountView.swift
//  KartStopper
//
//  Created by Ashish Brahma on 20/09/26.
//
//  A SwiftUI text field view that edits the monthly
//  budget amount in preferences.

import SwiftUI
import CoreData
internal import Combine

struct EditBudgetAmountView: View {
    @ObservedObject var viewModel: ViewModel
    @ObservedObject var preferencesModel: PreferencesModel
    @ObservedObject var notificationsModel: NotificationsModel
    
    @Environment(\.locale) private var locale
    @Environment(\.managedObjectContext) private var viewContext
    
    @FocusState private var isFocused: Bool
    
    private var currencyCode: String {
        locale.currency?.identifier ?? "USD"
    }
    
    private var isValidAmount: Bool {
        if let savedAmount = preferencesModel.budgetAmount {
            return savedAmount > 0
        }
        return false
    }
    
    private var unlockInformation: String {
        let nextDate = Date.nextMonthStartDate.formatted(date: .complete,
                                                         time: .omitted)
        
        return "Budget amount would be unlocked for modification on \(nextDate)."
    }
    
    private var sectionTitle: String {
        viewModel.budget.isLocked ? "Amount" : "Enter an amount"
    }
    
    var body: some View {
        Form {
            Section {
                TextField(
                    "Budget amount in \(currencyCode)",
                    value: $preferencesModel.budgetAmount,
                    format: .currency(code: currencyCode)
                )
                .focused($isFocused)
                .keyboardType(.decimalPad)
                .disabled(viewModel.budget.isLocked)
                .foregroundStyle(viewModel.budget.isLocked ? .secondary : .primary)
            } header: {
                Text(sectionTitle)
            } footer: {
                budgetAmountFooter()
            }
            .listRowBackground(viewModel.budget.isLocked ? Color(.tertiarySystemFill) : Color(.secondarySystemGroupedBackground))
            
            Section {
                Toggle(
                    "Remind me to modify amount",
                    isOn: $viewModel.canRemindToModifyBudgetAmount
                )
            } header: {
                Text("Notifications")
            } footer: {
                Text("You'll receive a reminder on the first day of each month.")
            }
        }
        .navigationTitle("Monthly Budget")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            editorToolbar()
        }
        .onAppear {
            if !viewModel.budget.isLocked {
                isFocused = true
            }
        }
        .task {
            if viewModel.hasOnboarded {
                viewModel.budget.updateBudgetLock()
            }
        }
        .onChange(of: viewModel.budget.budgetAmount) { displayAmount in
            if displayAmount != nil {
                viewModel.objectWillChange.send()
                viewModel.budget.updateBudgetLock()
            }
        }
        .onChange(of: viewModel.canRemindToModifyBudgetAmount) { _ in
            updateEditAmountReminderFlag()
        }
    }
    
    private func updateAmount() {
        guard let savedAmount = preferencesModel.budgetAmount
        else { return }
        
        let displayAmount = viewModel.budget.budgetAmount
        
        if savedAmount != displayAmount {
            preferencesModel.objectWillChange.send()
            preferencesModel.saveData()
            
            viewModel.objectWillChange.send()
            if displayAmount == nil {
                viewModel.onboardingSteps -= 1
            }
            viewModel.budget.budgetAmount = savedAmount
            
            viewModel.validateOnboarding()
            viewModel.updateOnboardingState()
        }
    }
    
    private func updateEditAmountReminderFlag() {
        let savedFlag = preferencesModel.canRemindToModifyBudgetAmount
        
        let displayFlag = viewModel.canRemindToModifyBudgetAmount
        
        if savedFlag != displayFlag {
            preferencesModel.objectWillChange.send()
            preferencesModel.canRemindToModifyBudgetAmount = displayFlag
            preferencesModel.saveData()
            
            // TODO: Implement reminder alerts.
            if displayFlag {
                notificationsModel.scheduleEditAmountReminders()
            } else {
                notificationsModel.cancelEditAmountReminders()
            }
        }
    }
    
    @ViewBuilder
    private func budgetAmountFooter() -> some View {
        if viewModel.budget.isLocked {
            Label(unlockInformation, systemImage: "info.circle")
                .foregroundStyle(Color.info)
        } else {
            if #available(iOS 17, *) {
                if isFocused {
                    warningLabel()
                }
            } else {
                warningLabel()
            }
        }
        
    }
    
    private func warningLabel() -> some View {
        Label(Constants.Manage.monthlyBudgetWarning, systemImage: "exclamationmark.circle")
            .foregroundStyle(Color.warning)
    }
    
    @ToolbarContentBuilder
    private func editorToolbar() -> some ToolbarContent {
        ToolbarItemGroup(placement: .keyboard) {
            CancelToolbarButton {
                isFocused = false
            }
            Spacer()
            ConfirmToolbarButton {
                if isValidAmount {
                    updateAmount()
                    isFocused = false
                }
            }
            .disabled(!isValidAmount)
        }
    }
}

extension Date {
    static var nextMonthStartDate: Date {
        Calendar.current.date(
            byAdding: .month,
            value: 1,
            to: Date.startOfMonth(from: .now)
        ) ?? .distantFuture
    }
}

#Preview("Onboarded") {
    let context = PersistenceController.preview.container.viewContext
    let viewModel = ViewModel.preview
    let preferencesModel = PreferencesModel()
    NavigationStack {
        EditBudgetAmountView(
            viewModel: viewModel,
            preferencesModel: preferencesModel,
            notificationsModel: NotificationsModel()
        )
    }
    .task {
        preferencesModel.budgetAmount = viewModel.budget.budgetAmount
        viewModel.update(context: context)
    }
}

#Preview("Not Onboarded") {
    let viewModel = ViewModel(budget: Budget(), hasOnboarded: false)
    NavigationStack {
        EditBudgetAmountView(
            viewModel: viewModel,
            preferencesModel: PreferencesModel(),
            notificationsModel: NotificationsModel()
        )
    }
}

