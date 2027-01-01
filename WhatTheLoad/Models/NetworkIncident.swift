import Foundation

enum NetworkIncidentType: String, Codable {
    case gatewayUnreachable
    case internetOutage
    case dnsFailure
    case unstableLink
}

struct NetworkIncident: Codable {
    let type: NetworkIncidentType
    let title: String
    let hint: String
}

enum NetworkIncidentAnalyzer {
    static func detect(from wifi: WiFiMetrics?) -> NetworkIncident? {
        guard let wifi else { return nil }

        if wifi.isInternetReachable == false {
            // Some routers never answer on the port that is tried, so a silent
            // router only counts when the internet is gone as well.
            if wifi.isRouterReachable == false {
                return NetworkIncident(
                    type: .gatewayUnreachable,
                    title: "The router isn’t answering",
                    hint: "Check that the router has power, and that you are close enough to it."
                )
            }
            guard wifi.routerIP != nil else { return nil }
            return NetworkIncident(
                type: .internetOutage,
                title: "The internet is down, but your router is fine",
                hint: "Restart the router, or ask your provider if there is an outage."
            )
        }
        if wifi.isInternetReachable == true, wifi.isDNSFailing {
            return NetworkIncident(
                type: .dnsFailure,
                title: "Websites can’t be found",
                hint: "The internet answers, but the name server doesn’t. Try another DNS server in Network settings."
            )
        }
        let loss = wifi.internetPacketLoss ?? 0
        let jitter = wifi.internetJitter ?? 0
        if loss >= 5 || jitter >= 60 {
            return NetworkIncident(
                type: .unstableLink,
                title: "The connection stutters",
                hint: "Calls and video may break up. Moving closer to the router often helps."
            )
        }
        return nil
    }
}
