import BillingSDK
import SwiftUI

struct ContentView: View {
  @StateObject private var viewModel = BillingViewModel()
  @State private var showingAlert = false
  @State private var alertMessage = ""
  @Environment(\.scenePhase) private var scenePhase

  var body: some View {
    NavigationStack {
      ScrollView {
        LazyVStack(spacing: 15) {
          HeaderView()

          StatusIndicatorsView(viewModel: viewModel)

          LoginToggleView(viewModel: viewModel)

          BuyButtonsView(viewModel: viewModel)

          EntitlementsView(viewModel: viewModel)

          CustomerPortalView(viewModel: viewModel)

        }
        .padding()
      }
      .navigationBarBackButtonHidden(true)
      .toolbar(.hidden, for: .navigationBar)
      .alert("Message", isPresented: $showingAlert) {
        Button("OK", role: .cancel) {}
      } message: {
        Text(alertMessage)
      }
      .onReceive(viewModel.$alertMessage) { message in
        if !message.isEmpty {
          alertMessage = message
          showingAlert = true
        }
      }
      .onChange(of: scenePhase) { _, newPhase in
        if newPhase == .active {
          Task {
            await viewModel.loadEntitlements(forceRefresh: true)
          }
        }
      }
    }
  }
}

// MARK: - Button Styles

struct PrimaryButtonStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .padding(.horizontal, 20)
      .padding(.vertical, 10)
      .background(Color.blue)
      .foregroundColor(.white)
      .cornerRadius(8)
      .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
  }
}

struct SecondaryButtonStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .padding(.horizontal, 20)
      .padding(.vertical, 10)
      .background(Color.gray.opacity(0.2))
      .foregroundColor(.primary)
      .cornerRadius(8)
      .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
  }
}

// MARK: - Sub Views

struct HeaderView: View {
  var body: some View {
    Text("BillingSDK Demo")
      .font(.largeTitle)
      .fontWeight(.bold)
      .padding()
  }
}

struct StatusIndicatorsView: View {
  @ObservedObject var viewModel: BillingViewModel

  var body: some View {
    HStack(spacing: 30) {
      // Login Status
      HStack {
        Circle()
          .fill(viewModel.hasSessionPresent ? Color.blue : Color.orange)
          .frame(width: 12, height: 12)
        Text(viewModel.hasSessionPresent ? "Session Active" : "No Session")
          .font(.subheadline)
          .foregroundColor(.secondary)
      }
    }
    .padding(.bottom, 10)
  }
}

struct LoginToggleView: View {
  @ObservedObject var viewModel: BillingViewModel

  var body: some View {
    Toggle("Simulate Session State", isOn: $viewModel.hasSessionPresent)
      .padding(.horizontal)
      .onChange(of: viewModel.hasSessionPresent) { _, _ in
        Task {
          await viewModel.handleLoginToggle()
        }
      }
  }
}

struct BuyButtonsView: View {
  @ObservedObject var viewModel: BillingViewModel

  var body: some View {
    let hasPremiumAccess = viewModel.hasPremiumAccess ?? false
    let showBuyButtons = !hasPremiumAccess && viewModel.entitlementsReady

    if (viewModel.isLoadingBuyButtons || (!viewModel.buyButtons.isEmpty && showBuyButtons)) {
      VStack(alignment: .leading, spacing: 10) {
        Text("Buy Buttons")
          .font(.title2)
          .fontWeight(.semibold)

        if viewModel.isLoadingBuyButtons {
          HStack {
            ProgressView()
              .scaleEffect(0.8)
            Text("Loading buy buttons...")
              .font(.subheadline)
              .foregroundColor(.secondary)
          }
          .frame(maxWidth: .infinity, alignment: .center)
          .padding(.vertical, 20)
        } else {
          ForEach(viewModel.buyButtons, id: \.id) { buyButton in
            VStack(alignment: .leading, spacing: 8) {
              buyButton.view()
            }
          }
        }
      }
      .padding()
      .background(Color.gray.opacity(0.1))
      .cornerRadius(10)
    }
  }
}

struct EntitlementsView: View {
  @ObservedObject var viewModel: BillingViewModel

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        Text("Entitlements")
          .font(.title2)
          .fontWeight(.semibold)

        if !viewModel.hasSessionPresent {
          Text("(Session required)")
            .font(.caption)
            .foregroundColor(.orange)
        }
      }

      if !viewModel.hasSessionPresent {
        Text("Please establish a session to view your entitlements")
          .font(.subheadline)
          .foregroundColor(.secondary)
          .frame(maxWidth: .infinity, alignment: .center)
          .padding(.vertical, 20)
      } else if viewModel.isLoadingEntitlements {
        HStack {
          ProgressView()
            .scaleEffect(0.8)
          Text("Loading entitlements...")
            .font(.subheadline)
            .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.vertical, 20)
      } else if viewModel.entitlements.isEmpty {
        Text("No active entitlements")
          .font(.subheadline)
          .foregroundColor(.secondary)
          .frame(maxWidth: .infinity, alignment: .center)
          .padding(.vertical, 20)
      } else {
        EntitlementsTableView(entitlements: viewModel.entitlements)
      }

      if viewModel.hasSessionPresent, let hasAccess = viewModel.hasPremiumAccess {
        HStack {
          Text("Premium Access:")
          Text(hasAccess ? "✅ Granted" : "❌ Denied")
            .fontWeight(.semibold)
            .foregroundColor(hasAccess ? .green : .red)
        }
      }
    }
    .padding()
    .background(Color.gray.opacity(0.1))
    .cornerRadius(10)
  }
}

struct EntitlementsTableView: View {
  let entitlements: [Entitlement]

  var body: some View {
    VStack(spacing: 0) {
      // Header
      HStack {
        Text("Lookup Key")
          .font(.caption)
          .fontWeight(.semibold)
          .foregroundColor(.secondary)
          .frame(maxWidth: .infinity, alignment: .leading)

        Text("Status")
          .font(.caption)
          .fontWeight(.semibold)
          .foregroundColor(.secondary)
          .frame(width: 80, alignment: .center)
      }
      .padding(.horizontal, 12)
      .padding(.vertical, 8)
      .background(Color.gray.opacity(0.1))

      // Entitlements rows
      ForEach(Array(entitlements.enumerated()), id: \.element.id) { index, entitlement in
        HStack {
          Text(entitlement.lookupKey)
            .font(.subheadline)
            .frame(maxWidth: .infinity, alignment: .leading)

          Text("Active")
            .font(.caption)
            .fontWeight(.medium)
            .foregroundColor(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.green)
            .cornerRadius(4)
            .frame(width: 80, alignment: .center)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(index % 2 == 0 ? Color.white : Color.gray.opacity(0.05))
      }
    }
    .background(Color.white)
    .cornerRadius(8)
    .overlay(
      RoundedRectangle(cornerRadius: 8)
        .stroke(Color.gray.opacity(0.2), lineWidth: 1)
    )
  }
}

struct CustomerPortalView: View {
  @ObservedObject var viewModel: BillingViewModel

  var body: some View {
    VStack(spacing: 5) {
      Button(action: {
        viewModel.openCustomerPortal()
      }) {
        HStack {
          if viewModel.isLoadingCustomerPortal {
            ProgressView()
              .scaleEffect(0.8)
              .foregroundColor(.white)
          }
          Text(viewModel.isLoadingCustomerPortal ? "Opening..." : "Open Customer Portal")
        }
      }
      .buttonStyle(SecondaryButtonStyle())
      .disabled(!viewModel.hasSessionPresent || viewModel.isLoadingCustomerPortal)
      .opacity(viewModel.hasSessionPresent && !viewModel.isLoadingCustomerPortal ? 1.0 : 0.6)

      if !viewModel.hasSessionPresent {
        Text("Session required")
          .font(.caption)
          .foregroundColor(.orange)
      }
    }
  }
}

#Preview {
  ContentView()
}
