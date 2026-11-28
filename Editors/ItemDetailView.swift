//
//  ItemDetailView.swift
//  KartStopper
//
//  Created by Ashish Brahma on 05/11/25.
//
//  A SwiftUI view that edits an existing item's data.

import SwiftUI
import CoreData
internal import OSLog

struct ItemDetailView: View {
    @ObservedObject var viewModel: ViewModel
    @ObservedObject var validator: ValidatorModel
    var cart: CDCart
    var item: CDItem
    @Binding var isEditActive: Bool
    let allowEditModeToDismiss: Bool
    
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    
    @State private var name = ""
    @State private var notes = ""
    @State private var price: Double = 0.00
    
    typealias ItemDetailNavigation = List
    
    private enum Field: Hashable {
        case name
        case price
        case notes
    }
    @FocusState private var focusedField: Field?
    
    private var isValidName: Bool {
        switch validator.error {
        case .nameIsEmpty, .containsInvalidCharacters, .itemExists(editorKind: .edit):
            false
        default:
            true
        }
    }
    
    private var currencyCode: String {
        locale.currency?.identifier ?? "USD"
    }
    
    private var creationDate: String {
        item.displayDate.formatted(date: .abbreviated,time: .shortened)
    }
    
    var body: some View {
        GeometryReader { proxy in
            NavigationStack {
                ItemDetailNavigation {
                    Section {
                        if item.imageURL != nil {
                            displayImage(proxy: proxy)
                        } else {
                            placeholderImage(proxy: proxy)
                        }
                    }
                    .listRowBackground(Color.clear)
                    
                    if isEditActive {
                        Section("Created On") {
                            Text(creationDate)
                            .foregroundStyle(.secondary)
                        }
                        .listRowBackground(Color(.tertiarySystemFill))
                    } else {
                        LabeledContent("Created On", value: creationDate)
                    }
                    
                    if isEditActive {
                        Section {
                            HStack {
                                TextField("Enter a name for the item", text: $name)
                                    .autocorrectionDisabled()
                                    .textInputAutocapitalization(.words)
                                    .focused($focusedField, equals: .name)
                                    .foregroundStyle(isValidName ? Color.primary : Color.red)
                                    .submitLabel(.next)
                                    .onSubmit {
                                        validateInput()
                                        focusedField = .price
                                    }
                                
                                if focusedField == .name && !name.isEmpty {
                                    ClearButton {
                                        name = ""
                                    }
                                }
                            }
                        } header: {
                            Text("Item Name")
                        } footer: {
                            if !isValidName {
                                if let error = validator.error {
                                    Text(error.message)
                                        .foregroundStyle(Color.red)
                                }
                            }
                        }
                    } else {
                        LabeledContent("Item Name", value: name)
                    }
                        
                    
                    if isEditActive {
                        Section("Price") {
                            HStack {
                                TextField("Enter price (\(currencyCode))",
                                          value: $price,
                                          format: .currency(code: currencyCode))
                                .keyboardType(.decimalPad)
                                .focused($focusedField, equals: .price)
                                
                                if focusedField == .price && price != 0 {
                                    ClearButton {
                                        price = 0
                                    }
                                }
                            }
                        }
                    } else {
                        LabeledContent("Price", value: price, format: .currency(code: currencyCode))
                    }
                    
                    if isEditActive {
                        Section("Item Description") {
                            HStack(alignment: .top) {
                                TextField("Add notes (optional)", text: $notes, axis: .vertical)
                                    .lineLimit(Design.descriptionFieldLineLimit)
                                    .frame(height:Design.descriptionFieldHeight, alignment: .top)
                                    .focused($focusedField, equals: .notes)
                                
                                if focusedField == .notes && !notes.isEmpty {
                                    ClearButton {
                                        notes = ""
                                    }
                                }
                            }
                        }
                    } else {
                        LabeledContent("Item Description", value: notes)
                    }
                }
                .navigationTitle(item.displayName)
                .scrollContentBackground(.hidden)
                .background(Color.background)
                .toolbar {
                    toolbarContent()
                }
                .environment(\.editMode, .constant(isEditActive ? EditMode.active : EditMode.inactive))
            }
            .onAppear {
                reset()
                focusedField = .name
            }
            .onChange(of: name) { _ in
                validator.error = nil
            }
            .onChange(of: isEditActive) { newState in
                if newState {
                    typealias ItemDetailNavigation = Form
                }
            }
        }
    }
    
    @ToolbarContentBuilder
    private func toolbarContent() -> some ToolbarContent {
        if isEditActive {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    focusedField = nil
                }
            }
            ToolbarItem(placement: .cancellationAction) {
                CancelToolbarButton {
                    reset()
                    if allowEditModeToDismiss {
                        dismiss()
                    } else {
                        withAnimation {
                            isEditActive = false
                        }
                    }
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                ConfirmToolbarButton {
                    validateInput()
                    if validator.error == nil {
                        updateItem()
                        validator.reset()
                        if allowEditModeToDismiss {
                            dismiss()
                        } else {
                            withAnimation {
                                isEditActive = false
                            }
                        }
                    }
                }
                .disabled(name.isEmpty)
            }
            if focusedField == .price {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Next") {
                        focusedField = .notes
                    }
                }
            }
        } else {
            ToolbarItem(placement: .topBarLeading) {
                Button("Dismiss") {
                    dismiss()
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button("Edit") {
                    withAnimation {
                        isEditActive = true
                        focusedField = .name
                    }
                }
            }
        }
    }
    
    private func displayImage(proxy: GeometryProxy) -> some View {
        AsyncImage(url: item.imageURL) { image in
            image
                .resizable()
                .clipShape(.rect(cornerRadius: Design.avatarDetailCornerRadius))
        } placeholder: {
            ProgressView()
        }
        .frame(width: proxy.size.width/1.11,
               height: proxy.size.height/2)
    }
    
    private func placeholderImage(proxy: GeometryProxy) -> some View {
        RoundedRectangle(cornerRadius: Design.avatarDetailCornerRadius)
            .fill(item.itemColor)
            .overlay {
                if !name.isEmpty {
                    Text(String(name.first!))
                        .font(.system(size: Design.avatarDetailTextFontSize))
                }
            }
            .frame(width: proxy.size.width/1.11,
                   height: proxy.size.height/2)
    }
    
    private func updateItem() {
        withAnimation {
            if !name.isEmpty {
                item.name = name
            }
            
            if !notes.isEmpty {
                item.notes = notes
            }
            
            if price != 0.0 {
                item.price = price
            }
            saveContext()
            viewModel.update(context: viewContext)
        }
    }
    
    private func saveContext() {
        do {
            try viewContext.save()
        } catch {
            let logger = PersistenceController.shared.logger
            logger.error("Failed to update item. \(error.localizedDescription)")
        }
    }
    
    private func validateInput() {
        if name == item.displayName { return }
        
        do {
            validator.itemName = name
            validator.cartName = cart.displayName
            try validator.validateItem(
                editorKind: .edit,
                context: viewContext
            )
        } catch {
            if let err = error as? ValidationError {
                validator.error = err
            } else {
                let logger = validator.logger
                logger.error("Failed to validate item.\(error.localizedDescription)")
            }
        }
    }
    
    private func reset() {
        name = item.name ?? ""
        notes = item.notes ?? ""
        price = item.price
        validator.reset()
    }
}

#Preview("Edit Inactive") {
    ItemDetailView(
        viewModel: .preview,
        validator: ValidatorModel(),
        cart: .preview,
        item: .preview,
        isEditActive: .constant(false),
        allowEditModeToDismiss: false
    )
}

#Preview("Edit Active") {
    ItemDetailView(
        viewModel: .preview,
        validator: ValidatorModel(),
        cart: .preview,
        item: .preview,
        isEditActive: .constant(true),
        allowEditModeToDismiss: false
    )
}

