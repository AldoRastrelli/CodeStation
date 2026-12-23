import Foundation

/// Where a folder or a top-level environment is listed in the sidebar.
enum SidebarSection: Hashable {
    case ungrouped
    case group(UUID)
}

/// A sidebar header the user picked as the place for new folders and environments.
enum SidebarContainer: Hashable {
    case account(UUID)
    case folder(UUID)
}
