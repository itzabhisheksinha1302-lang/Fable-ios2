import Foundation
import SwiftUI

struct FablePlugin: Identifiable, Equatable {
    let id: String
    let name: String
    let subtitle: String
    let category: String
    let iconSymbol: String
    let badgeText: String
    let accentColors: [Color]
    let mcpAuthURL: URL
    let starterPrompts: [String]

    init(
        id: String,
        name: String,
        subtitle: String,
        category: String,
        iconSymbol: String = "puzzlepiece.extension.fill",
        badgeText: String,
        accentColors: [Color],
        mcpAuthURL: URL,
        starterPrompts: [String]? = nil
    ) {
        self.id = id
        self.name = name
        self.subtitle = subtitle
        self.category = category
        self.iconSymbol = iconSymbol
        self.badgeText = badgeText
        self.accentColors = accentColors
        self.mcpAuthURL = mcpAuthURL
        self.starterPrompts = starterPrompts ?? [
            "@\(name) Help me get started with \(subtitle.lowercased()).",
            "@\(name) Summarize my recent \(name) activity and highlight key next steps.",
            "@\(name) Create a structured workflow using \(name)."
        ]
    }

    static let categories: [String] = [
        "Productivity",
        "Communication",
        "Creativity",
        "Developer & Security",
        "Business & Operations",
        "Data & Analytics",
        "Finance",
        "Travel",
        "Education",
        "Scientific Research",
        "Healthcare & Fitness",
        "Entertainment",
        "Real Estate",
        "Other"
    ]

    static let catalog: [FablePlugin] = [
        // Productivity
        FablePlugin(
            id: "browser",
            name: "Browser",
            subtitle: "Browse and research live web pages",
            category: "Productivity",
            badgeText: "WB",
            accentColors: [Color(red: 0.48, green: 0.72, blue: 0.98), Color(red: 0.62, green: 0.85, blue: 0.92)],
            mcpAuthURL: URL(string: "https://modelcontextprotocol.io")!
        ),
        FablePlugin(
            id: "notion",
            name: "Notion",
            subtitle: "Create docs, tasks, databases",
            category: "Productivity",
            badgeText: "N",
            accentColors: [Color(red: 0.56, green: 0.80, blue: 0.96), Color(red: 0.62, green: 0.88, blue: 0.84)],
            mcpAuthURL: URL(string: "https://api.notion.com/v1/oauth/authorize")!,
            starterPrompts: [
                "@Notion Create a beautiful weekly planner in Notion with a task board, daily priorities, notes, ideas, and example tasks.",
                "@Notion Help me prepare for an upcoming meeting: research the context and create a Notion meeting note with a tailored agenda.",
                "@Notion Turn an engineering spec or PRD into structured tasks and milestones."
            ]
        ),
        FablePlugin(
            id: "firecrawl",
            name: "Firecrawl",
            subtitle: "Search and extract web data",
            category: "Productivity",
            badgeText: "FC",
            accentColors: [Color(red: 0.98, green: 0.56, blue: 0.34), Color(red: 0.98, green: 0.76, blue: 0.42)],
            mcpAuthURL: URL(string: "https://www.firecrawl.dev/app")!
        ),
        FablePlugin(
            id: "metricool",
            name: "Metricool",
            subtitle: "Analyze and schedule posts",
            category: "Productivity",
            badgeText: "MC",
            accentColors: [Color(red: 0.74, green: 0.92, blue: 0.34), Color(red: 0.52, green: 0.84, blue: 0.62)],
            mcpAuthURL: URL(string: "https://app.metricool.com")!
        ),

        // Communication
        FablePlugin(
            id: "slack",
            name: "Slack",
            subtitle: "Read and manage Slack",
            category: "Communication",
            badgeText: "SL",
            accentColors: [Color(red: 0.62, green: 0.76, blue: 0.98), Color(red: 0.86, green: 0.64, blue: 0.92)],
            mcpAuthURL: URL(string: "https://slack.com/oauth/v2/authorize")!
        ),
        FablePlugin(
            id: "teams",
            name: "Teams",
            subtitle: "Summarize Teams and follow up",
            category: "Communication",
            badgeText: "TM",
            accentColors: [Color(red: 0.44, green: 0.48, blue: 0.94), Color(red: 0.64, green: 0.68, blue: 0.98)],
            mcpAuthURL: URL(string: "https://login.microsoftonline.com")!
        ),
        FablePlugin(
            id: "zoom",
            name: "Zoom",
            subtitle: "Insights from Zoom",
            category: "Communication",
            badgeText: "ZM",
            accentColors: [Color(red: 0.24, green: 0.56, blue: 0.98), Color(red: 0.48, green: 0.76, blue: 0.98)],
            mcpAuthURL: URL(string: "https://zoom.us/oauth/authorize")!
        ),

        // Creativity
        FablePlugin(
            id: "canva",
            name: "Canva",
            subtitle: "Create, review, edit designs",
            category: "Creativity",
            badgeText: "CV",
            accentColors: [Color(red: 0.16, green: 0.78, blue: 0.86), Color(red: 0.54, green: 0.42, blue: 0.96)],
            mcpAuthURL: URL(string: "https://www.canva.com/api/oauth/authorize")!
        ),
        FablePlugin(
            id: "figma",
            name: "Figma",
            subtitle: "Create designs, ship to code",
            category: "Creativity",
            badgeText: "FG",
            accentColors: [Color(red: 0.88, green: 0.58, blue: 0.92), Color(red: 0.55, green: 0.72, blue: 0.98)],
            mcpAuthURL: URL(string: "https://www.figma.com/oauth")!
        ),
        FablePlugin(
            id: "product-design",
            name: "Product Design",
            subtitle: "Explore and prototype ideas",
            category: "Creativity",
            badgeText: "PD",
            accentColors: [Color(red: 0.72, green: 0.42, blue: 0.96), Color(red: 0.90, green: 0.56, blue: 0.92)],
            mcpAuthURL: URL(string: "https://modelcontextprotocol.io")!
        ),
        FablePlugin(
            id: "creative-production",
            name: "Creative Production",
            subtitle: "Create marketing visuals from briefs",
            category: "Creativity",
            badgeText: "CP",
            accentColors: [Color(red: 0.56, green: 0.52, blue: 0.96), Color(red: 0.78, green: 0.66, blue: 0.98)],
            mcpAuthURL: URL(string: "https://modelcontextprotocol.io")!
        ),

        // Developer & Security
        FablePlugin(
            id: "github",
            name: "GitHub",
            subtitle: "Inspect repos, issues, pull requests",
            category: "Developer & Security",
            badgeText: "GH",
            accentColors: [Color(red: 0.46, green: 0.64, blue: 0.98), Color(red: 0.68, green: 0.60, blue: 0.96)],
            mcpAuthURL: URL(string: "https://github.com/login/oauth/authorize")!
        ),
        FablePlugin(
            id: "supabase",
            name: "Supabase",
            subtitle: "Manage and query databases",
            category: "Developer & Security",
            badgeText: "SB",
            accentColors: [Color(red: 0.24, green: 0.80, blue: 0.56), Color(red: 0.42, green: 0.88, blue: 0.76)],
            mcpAuthURL: URL(string: "https://api.supabase.com/v1/oauth/authorize")!
        ),
        FablePlugin(
            id: "vercel",
            name: "Vercel",
            subtitle: "Build and deploy apps",
            category: "Developer & Security",
            badgeText: "VC",
            accentColors: [Color(white: 0.35), Color(white: 0.65)],
            mcpAuthURL: URL(string: "https://vercel.com/oauth/authorize")!
        ),
        FablePlugin(
            id: "remote-desktop",
            name: "Remote Desktop",
            subtitle: "Use your computer from chat",
            category: "Developer & Security",
            badgeText: "DC",
            accentColors: [Color(white: 0.30), Color(white: 0.55)],
            mcpAuthURL: URL(string: "https://modelcontextprotocol.io")!
        ),
        FablePlugin(
            id: "tinyfish",
            name: "TinyFish",
            subtitle: "Automate, monitor and research",
            category: "Developer & Security",
            badgeText: "TF",
            accentColors: [Color(red: 0.98, green: 0.62, blue: 0.32), Color(red: 0.98, green: 0.80, blue: 0.45)],
            mcpAuthURL: URL(string: "https://modelcontextprotocol.io")!
        ),
        FablePlugin(
            id: "codex-security",
            name: "Codex Security",
            subtitle: "Security scanning for your codebase",
            category: "Developer & Security",
            badgeText: "CS",
            accentColors: [Color(red: 0.38, green: 0.58, blue: 0.98), Color(red: 0.56, green: 0.78, blue: 0.98)],
            mcpAuthURL: URL(string: "https://modelcontextprotocol.io")!
        ),
        FablePlugin(
            id: "malwarebytes",
            name: "Malwarebytes",
            subtitle: "Verify links, domains, phones",
            category: "Developer & Security",
            badgeText: "MB",
            accentColors: [Color(red: 0.14, green: 0.44, blue: 0.98), Color(red: 0.42, green: 0.68, blue: 0.98)],
            mcpAuthURL: URL(string: "https://my.malwarebytes.com")!
        ),
        FablePlugin(
            id: "privacyhawk",
            name: "PrivacyHawk",
            subtitle: "Protect your personal data",
            category: "Developer & Security",
            badgeText: "PH",
            accentColors: [Color(red: 0.88, green: 0.24, blue: 0.24), Color(red: 0.96, green: 0.48, blue: 0.42)],
            mcpAuthURL: URL(string: "https://privacyhawk.com")!
        ),
        FablePlugin(
            id: "ajaxx",
            name: "AJAXX Data Scrubber",
            subtitle: "Remove exposed personal data",
            category: "Developer & Security",
            badgeText: "AX",
            accentColors: [Color(red: 0.16, green: 0.72, blue: 0.88), Color(red: 0.26, green: 0.44, blue: 0.86)],
            mcpAuthURL: URL(string: "https://modelcontextprotocol.io")!
        ),

        // Business & Operations
        FablePlugin(
            id: "shopify",
            name: "Shopify",
            subtitle: "Create and manage your store",
            category: "Business & Operations",
            badgeText: "SH",
            accentColors: [Color(red: 0.42, green: 0.78, blue: 0.34), Color(red: 0.62, green: 0.88, blue: 0.52)],
            mcpAuthURL: URL(string: "https://accounts.shopify.com")!
        ),
        FablePlugin(
            id: "sales",
            name: "Sales",
            subtitle: "Practical workflows for sales",
            category: "Business & Operations",
            badgeText: "SA",
            accentColors: [Color(red: 0.94, green: 0.62, blue: 0.44), Color(red: 0.64, green: 0.82, blue: 0.88)],
            mcpAuthURL: URL(string: "https://modelcontextprotocol.io")!
        ),
        FablePlugin(
            id: "windsor",
            name: "Windsor.ai",
            subtitle: "Marketing reports, manage ads",
            category: "Business & Operations",
            badgeText: "W.",
            accentColors: [Color(red: 0.18, green: 0.26, blue: 0.44), Color(red: 0.34, green: 0.46, blue: 0.68)],
            mcpAuthURL: URL(string: "https://onboard.windsor.ai")!
        ),
        FablePlugin(
            id: "vidiq",
            name: "vidIQ",
            subtitle: "Grow on YouTube, IG & TikTok",
            category: "Business & Operations",
            badgeText: "IQ",
            accentColors: [Color(red: 0.16, green: 0.48, blue: 0.98), Color(red: 0.38, green: 0.68, blue: 0.98)],
            mcpAuthURL: URL(string: "https://app.vidiq.com")!
        ),
        FablePlugin(
            id: "hubspot",
            name: "HubSpot",
            subtitle: "Insights to action in HubSpot",
            category: "Business & Operations",
            badgeText: "HS",
            accentColors: [Color(red: 0.98, green: 0.48, blue: 0.26), Color(red: 0.98, green: 0.68, blue: 0.44)],
            mcpAuthURL: URL(string: "https://app.hubspot.com/oauth/authorize")!
        ),

        // Data & Analytics
        FablePlugin(
            id: "gsc-wizard",
            name: "GSC Wizard - SEO analysis",
            subtitle: "Search Console, Bing and GA4",
            category: "Data & Analytics",
            badgeText: "GS",
            accentColors: [Color(red: 0.42, green: 0.54, blue: 0.92), Color(red: 0.68, green: 0.74, blue: 0.96)],
            mcpAuthURL: URL(string: "https://search.google.com/search-console")!
        ),
        FablePlugin(
            id: "posthog",
            name: "PostHog",
            subtitle: "Analyze your product data",
            category: "Data & Analytics",
            badgeText: "PH",
            accentColors: [Color(red: 0.96, green: 0.56, blue: 0.24), Color(red: 0.34, green: 0.64, blue: 0.98)],
            mcpAuthURL: URL(string: "https://app.posthog.com")!
        ),
        FablePlugin(
            id: "tubealfred",
            name: "TubeAlfred",
            subtitle: "Research YouTube videos",
            category: "Data & Analytics",
            badgeText: "TA",
            accentColors: [Color(red: 0.92, green: 0.20, blue: 0.22), Color(red: 0.98, green: 0.48, blue: 0.42)],
            mcpAuthURL: URL(string: "https://modelcontextprotocol.io")!
        ),
        FablePlugin(
            id: "zoominfo",
            name: "ZoomInfo",
            subtitle: "B2B data and GTM insights",
            category: "Data & Analytics",
            badgeText: "ZI",
            accentColors: [Color(red: 0.90, green: 0.22, blue: 0.24), Color(red: 0.96, green: 0.44, blue: 0.44)],
            mcpAuthURL: URL(string: "https://login.zoominfo.com")!
        ),

        // Finance
        FablePlugin(
            id: "public-equity",
            name: "Public Equity Investing",
            subtitle: "Public equity research",
            category: "Finance",
            badgeText: "PE",
            accentColors: [Color(red: 0.16, green: 0.68, blue: 0.34), Color(red: 0.38, green: 0.84, blue: 0.54)],
            mcpAuthURL: URL(string: "https://modelcontextprotocol.io")!
        ),
        FablePlugin(
            id: "ibkr",
            name: "Interactive Brokers (IBKR)",
            subtitle: "Analyze global markets",
            category: "Finance",
            badgeText: "IB",
            accentColors: [Color(red: 0.84, green: 0.20, blue: 0.24), Color(red: 0.94, green: 0.46, blue: 0.46)],
            mcpAuthURL: URL(string: "https://www.interactivebrokers.com")!
        ),
        FablePlugin(
            id: "binance",
            name: "Binance",
            subtitle: "Explore Binance market data",
            category: "Finance",
            badgeText: "BN",
            accentColors: [Color(red: 0.96, green: 0.76, blue: 0.18), Color(red: 0.98, green: 0.86, blue: 0.44)],
            mcpAuthURL: URL(string: "https://accounts.binance.com")!
        ),
        FablePlugin(
            id: "stripe",
            name: "Stripe",
            subtitle: "Accept payments, grow revenue",
            category: "Finance",
            badgeText: "ST",
            accentColors: [Color(red: 0.39, green: 0.36, blue: 0.98), Color(red: 0.58, green: 0.56, blue: 0.98)],
            mcpAuthURL: URL(string: "https://connect.stripe.com/oauth/authorize")!
        ),

        // Travel
        FablePlugin(
            id: "booking",
            name: "Booking.com",
            subtitle: "Find all best stays and more",
            category: "Travel",
            badgeText: "B.",
            accentColors: [Color(red: 0.08, green: 0.28, blue: 0.66), Color(red: 0.24, green: 0.52, blue: 0.88)],
            mcpAuthURL: URL(string: "https://www.booking.com")!
        ),
        FablePlugin(
            id: "skyscanner",
            name: "Skyscanner",
            subtitle: "Find cheap flights",
            category: "Travel",
            badgeText: "SS",
            accentColors: [Color(red: 0.10, green: 0.52, blue: 0.96), Color(red: 0.36, green: 0.74, blue: 0.98)],
            mcpAuthURL: URL(string: "https://www.skyscanner.net")!
        ),
        FablePlugin(
            id: "expedia",
            name: "Expedia",
            subtitle: "Plan travel, flights & hotels",
            category: "Travel",
            badgeText: "EX",
            accentColors: [Color(red: 0.98, green: 0.82, blue: 0.20), Color(red: 0.98, green: 0.90, blue: 0.48)],
            mcpAuthURL: URL(string: "https://www.expedia.com")!
        ),
        FablePlugin(
            id: "trip",
            name: "Trip.com",
            subtitle: "All-in-one Travel Companion",
            category: "Travel",
            badgeText: "TR",
            accentColors: [Color(red: 0.20, green: 0.44, blue: 0.98), Color(red: 0.44, green: 0.64, blue: 0.98)],
            mcpAuthURL: URL(string: "https://www.trip.com")!
        ),

        // Education
        FablePlugin(
            id: "consensus",
            name: "Consensus",
            subtitle: "Search peer-reviewed research",
            category: "Education",
            badgeText: "CN",
            accentColors: [Color(red: 0.14, green: 0.68, blue: 0.94), Color(red: 0.44, green: 0.84, blue: 0.96)],
            mcpAuthURL: URL(string: "https://consensus.app")!
        ),
        FablePlugin(
            id: "zotero",
            name: "Zotero",
            subtitle: "Find papers and add citations",
            category: "Education",
            badgeText: "Z",
            accentColors: [Color(red: 0.84, green: 0.22, blue: 0.26), Color(red: 0.94, green: 0.48, blue: 0.48)],
            mcpAuthURL: URL(string: "https://www.zotero.org/oauth/authorize")!
        ),
        FablePlugin(
            id: "scispace",
            name: "SciSpace",
            subtitle: "For science and research",
            category: "Education",
            badgeText: "SC",
            accentColors: [Color(red: 0.36, green: 0.68, blue: 0.94), Color(red: 0.96, green: 0.62, blue: 0.32)],
            mcpAuthURL: URL(string: "https://scispace.com")!
        ),

        // Scientific Research
        FablePlugin(
            id: "undermind",
            name: "Undermind",
            subtitle: "Find and read research papers",
            category: "Scientific Research",
            badgeText: "UM",
            accentColors: [Color(red: 0.16, green: 0.44, blue: 0.92), Color(red: 0.42, green: 0.64, blue: 0.96)],
            mcpAuthURL: URL(string: "https://www.undermind.ai")!
        ),
        FablePlugin(
            id: "life-sciences",
            name: "Life Sciences Literature",
            subtitle: "Find biomedical papers & preprints",
            category: "Scientific Research",
            badgeText: "LS",
            accentColors: [Color(red: 0.34, green: 0.56, blue: 0.94), Color(red: 0.56, green: 0.74, blue: 0.96)],
            mcpAuthURL: URL(string: "https://pubmed.ncbi.nlm.nih.gov")!
        ),
        FablePlugin(
            id: "ngs-workbench",
            name: "NGS Analysis Workbench",
            subtitle: "Analyze sequencing data",
            category: "Scientific Research",
            badgeText: "NG",
            accentColors: [Color(red: 0.18, green: 0.62, blue: 0.88), Color(red: 0.38, green: 0.80, blue: 0.94)],
            mcpAuthURL: URL(string: "https://modelcontextprotocol.io")!
        ),

        // Healthcare & Fitness
        FablePlugin(
            id: "hevy",
            name: "Hevy",
            subtitle: "Gym workout plans and insights",
            category: "Healthcare & Fitness",
            badgeText: "HV",
            accentColors: [Color(white: 0.25), Color(white: 0.48)],
            mcpAuthURL: URL(string: "https://www.hevyapp.com")!
        ),
        FablePlugin(
            id: "coros",
            name: "COROS",
            subtitle: "Know your training. Plan ahead",
            category: "Healthcare & Fitness",
            badgeText: "CR",
            accentColors: [Color(red: 0.90, green: 0.20, blue: 0.34), Color(red: 0.96, green: 0.46, blue: 0.54)],
            mcpAuthURL: URL(string: "https://training.coros.com")!
        ),
        FablePlugin(
            id: "fitness-ai",
            name: "Fitness AI Connector",
            subtitle: "AI coach for your Garmin data",
            category: "Healthcare & Fitness",
            badgeText: "FA",
            accentColors: [Color(red: 0.24, green: 0.80, blue: 0.78), Color(red: 0.34, green: 0.60, blue: 0.96)],
            mcpAuthURL: URL(string: "https://connect.garmin.com")!
        ),
        FablePlugin(
            id: "tredict",
            name: "Tredict",
            subtitle: "Analyze workouts, create plans",
            category: "Healthcare & Fitness",
            badgeText: "TD",
            accentColors: [Color(red: 0.12, green: 0.54, blue: 0.48), Color(red: 0.28, green: 0.74, blue: 0.66)],
            mcpAuthURL: URL(string: "https://www.tredict.com")!
        ),

        // Entertainment
        FablePlugin(
            id: "spotify",
            name: "Spotify",
            subtitle: "Music and podcasts for you",
            category: "Entertainment",
            badgeText: "SP",
            accentColors: [Color(red: 0.18, green: 0.82, blue: 0.42), Color(red: 0.36, green: 0.90, blue: 0.56)],
            mcpAuthURL: URL(string: "https://accounts.spotify.com/authorize")!
        ),
        FablePlugin(
            id: "apple-music",
            name: "Apple Music",
            subtitle: "Build playlists and find music",
            category: "Entertainment",
            badgeText: "AM",
            accentColors: [Color(red: 0.96, green: 0.26, blue: 0.38), Color(red: 0.98, green: 0.48, blue: 0.54)],
            mcpAuthURL: URL(string: "https://music.apple.com")!
        ),
        FablePlugin(
            id: "daily-tarot",
            name: "Daily Tarot",
            subtitle: "Draw cards and reflect",
            category: "Entertainment",
            badgeText: "DT",
            accentColors: [Color(red: 0.24, green: 0.28, blue: 0.56), Color(red: 0.44, green: 0.46, blue: 0.76)],
            mcpAuthURL: URL(string: "https://modelcontextprotocol.io")!
        ),
        FablePlugin(
            id: "flaim-fantasy",
            name: "Flaim Fantasy",
            subtitle: "Your fantasy sports leagues",
            category: "Entertainment",
            badgeText: "FF",
            accentColors: [Color(white: 0.32), Color(white: 0.58)],
            mcpAuthURL: URL(string: "https://modelcontextprotocol.io")!
        ),

        // Real Estate
        FablePlugin(
            id: "follow-up-boss",
            name: "Follow Up Boss",
            subtitle: "Your real estate CRM assistant",
            category: "Real Estate",
            badgeText: "FB",
            accentColors: [Color(red: 0.94, green: 0.42, blue: 0.34), Color(red: 0.34, green: 0.72, blue: 0.92)],
            mcpAuthURL: URL(string: "https://app.followupboss.com")!
        ),
        FablePlugin(
            id: "cloze",
            name: "Cloze",
            subtitle: "AI-driven real estate platform",
            category: "Real Estate",
            badgeText: "CZ",
            accentColors: [Color(red: 0.92, green: 0.56, blue: 0.24), Color(red: 0.32, green: 0.68, blue: 0.52)],
            mcpAuthURL: URL(string: "https://www.cloze.com")!
        ),
        FablePlugin(
            id: "boldtrail",
            name: "BoldTrail",
            subtitle: "Take action with BoldTrail",
            category: "Real Estate",
            badgeText: "BT",
            accentColors: [Color(red: 0.88, green: 0.24, blue: 0.84), Color(red: 0.96, green: 0.48, blue: 0.72)],
            mcpAuthURL: URL(string: "https://boldtrail.com")!
        ),

        // Other
        FablePlugin(
            id: "linkedin",
            name: "LinkedIn",
            subtitle: "Find the right professional",
            category: "Other",
            badgeText: "in",
            accentColors: [Color(red: 0.10, green: 0.46, blue: 0.82), Color(red: 0.30, green: 0.62, blue: 0.92)],
            mcpAuthURL: URL(string: "https://www.linkedin.com/oauth/v2/authorization")!
        ),
        FablePlugin(
            id: "etsy",
            name: "Etsy",
            subtitle: "Discover shops and handmade goods",
            category: "Other",
            badgeText: "E",
            accentColors: [Color(red: 0.94, green: 0.44, blue: 0.16), Color(red: 0.98, green: 0.64, blue: 0.36)],
            mcpAuthURL: URL(string: "https://www.etsy.com/oauth/connect")!
        )
    ]
}

struct FableSkill: Identifiable, Equatable {
    let id: String
    let name: String
    let description: String
    let instructionFragment: String

    static let catalog: [FableSkill] = [
        FableSkill(
            id: "structured-brief",
            name: "Structured Briefs",
            description: "Formats answers with clear bold lead-ins, status badges, and concise bullet lists.",
            instructionFragment: "Format responses cleanly with bold key points, short bullet lists, and [STATUS:Label|color] pills (e.g., [STATUS:Success|green]) when reporting outcomes."
        ),
        FableSkill(
            id: "visual-charts",
            name: "Virtual Graphs & Charts",
            description: "Lets FABLE render native interactive bar and line charts inside chat.",
            instructionFragment: "When presenting quantitative comparisons, trends, or metrics, include a native chart block using exact syntax:\n[FABLE_CHART: {\"title\":\"Title\",\"subtitle\":\"Subtitle\",\"kind\":\"bar\",\"points\":[{\"label\":\"A\",\"value\":42},{\"label\":\"B\",\"value\":78}]}]"
        ),
        FableSkill(
            id: "interactive-windows",
            name: "Interactive Choice Windows",
            description: "Lets FABLE present tappable decision cards when clarifying options.",
            instructionFragment: "ONLY when the user explicitly requests a quiz or multiple-choice question (never after regular answers), include:\n[FABLE_CHOICES: {\"prompt\":\"Question?\",\"options\":[\"Option 1\",\"Option 2\",\"Option 3\"]}]"
        ),
        FableSkill(
            id: "ios-architect",
            name: "Swift & iOS 15 Architect",
            description: "Prioritizes iOS 15 compatibility, SwiftUI, and low-memory patterns.",
            instructionFragment: "When writing Swift code, target Swift 5.9 and iOS 15.0 compatibility without iOS 16+ only APIs."
        )
    ]
}

struct FableConnector: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var mcpURL: String
    var bearerToken: String?
    var discoveredTools: [String]
    var isConnected: Bool

    enum CodingKeys: String, CodingKey {
        case id, name, mcpURL, bearerToken, discoveredTools, isConnected
    }

    init(
        id: UUID = UUID(),
        name: String,
        mcpURL: String,
        bearerToken: String? = nil,
        discoveredTools: [String] = [],
        isConnected: Bool = false
    ) {
        self.id = id
        self.name = name
        self.mcpURL = mcpURL
        self.bearerToken = bearerToken
        self.discoveredTools = discoveredTools
        self.isConnected = isConnected
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        mcpURL = try c.decode(String.self, forKey: .mcpURL)
        bearerToken = try c.decodeIfPresent(String.self, forKey: .bearerToken)
        discoveredTools = try c.decodeIfPresent([String].self, forKey: .discoveredTools) ?? []
        isConnected = try c.decodeIfPresent(Bool.self, forKey: .isConnected) ?? true
    }
}


struct CustomFableSkill: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var description: String
    var instructions: String
    var isEnabled: Bool

    init(id: UUID = UUID(), name: String, description: String, instructions: String, isEnabled: Bool = true) {
        self.id = id
        self.name = name
        self.description = description
        self.instructions = instructions
        self.isEnabled = isEnabled
    }
}

struct FableAppPermissions: Codable, Equatable {
    var calendarAndRemindersEnabled: Bool = false
    var mapsEnabled: Bool = false
    var mailEnabled: Bool = false
    var driveAndDocsEnabled: Bool = false
    var autoBrowseEnabled: Bool = false
    var spendingBudgetLimitUSD: Double = 50.0
    var requireApprovalForSensitiveActions: Bool = true

    static let `default` = FableAppPermissions()
}
