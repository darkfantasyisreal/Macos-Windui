return function(Creator)
	return {
		-- More soon!

		Primary = "Icon",
		Destructive = Color3.fromHex("#FF453A"),

		White = Color3.new(1, 1, 1),
		Black = Color3.new(0, 0, 0),

		Dialog = "Accent",
		PlaceholderText = "Placeholder",

		Background = "Accent",
		BackgroundTransparency = 0,
		Hover = "Text",

		PanelBackground = "White",
		PanelBackgroundTransparency = 0.95,

		WindowBackground = "Background",
		WindowBorder = "Outline",
		WindowBorderTransparency = 0.84,
		WindowDivider = "Outline",
		WindowDividerTransparency = 0.89,
		TopbarBackground = "SidebarBackground",
		TopbarBackgroundTransparency = 0.35,
		SidebarBackground = "Dialog",
		SidebarBackgroundTransparency = 0.25,

		WindowShadow = "Black",
		--WindowShadowTransparency = .7,

		WindowTopbarTitle = "Text",
		WindowTopbarAuthor = "Placeholder",
		WindowTopbarIcon = "Icon",
		WindowTopbarButtonIcon = "Icon",

		--WindowSearchBarBackground = "Background",
		WindowSearchBarBackground = "Dialog",

		TabBackground = "Hover",
		TabBackgroundHover = "Hover",
		TabBackgroundHoverTransparency = 0.94,
		TabBackgroundActive = "Primary",
		TabBackgroundActiveTransparency = 0.84,
		TabText = "Text",
		TabTextTransparency = 0.32,
		TabTextTransparencyActive = 0,
		TabTitle = "Text",
		TabIcon = "Icon",
		TabIconActive = "Primary",
		TabIconTransparency = 0.18,
		TabIconTransparencyActive = 0,
		TabBorderTransparency = 1,
		TabBorderTransparencyActive = 0.72,
		TabBorder = "Primary",

		ElementBackground = "Text",
		ElementBackgroundTransparency = 0.93,
		ElementBackgroundHover = Creator:AddColor("ElementBackground", "#ffffff", 1 / 12),
		ElementBorder = "Outline",
		ElementBorderTransparency = 0.91,
		ElementTitle = "Text",
		ElementDesc = "Text",
		ElementIcon = "Icon",

		PopupBackground = "Dialog",
		PopupBackgroundTransparency = "BackgroundTransparency",
		PopupTitle = "Text",
		PopupContent = "Text",
		PopupIcon = "Icon",

		DialogBackground = "Dialog",
		DialogBackgroundTransparency = "BackgroundTransparency",
		DialogTitle = "Text",
		DialogContent = "Text",
		DialogIcon = "Icon",

		Toggle = "Primary",
		ToggleBar = "White",

		Checkbox = "Primary",
		CheckboxIcon = "White",
		CheckboxBorder = "Outline",
		CheckboxBorderTransparency = 0.78,

		SliderIcon = "Icon",

		Slider = "Primary",
		SliderThumb = "White",
		SliderIconFrom = "SliderIcon",
		SliderIconTo = "SliderIcon",

		ProgressBar = "Primary",
		ProgressBarTrack = "Text",
		ProgressBarTrackTransparency = 0.88,
		ProgressBarText = "Text",

		SegmentedTrack = "Text",
		SegmentedTrackTransparency = 0.91,
		SegmentedThumb = "ElementBackground",
		SegmentedThumbTransparency = 0.04,
		SegmentedThumbBorder = "Outline",
		SegmentedThumbBorderTransparency = 0.84,

		Tooltip = Color3.fromHex("2C2C2E"),
		TooltipText = "White",
		TooltipSecondary = "Primary",
		TooltipSecondaryText = "White",

		TabSectionIcon = "Icon",

		SectionIcon = "Icon",

		SectionExpandIcon = "Icon",
		SectionExpandIconTransparency = 0.35,
		SectionBox = "Text",
		SectionBoxTransparency = 0.95,
		SectionBoxBorder = "Outline",
		SectionBoxBorderTransparency = 0.86,
		SectionBoxBackground = "Text",
		SectionBoxBackgroundTransparency = 0.96,

		SearchBarBorder = "Outline",
		SearchBarBorderTransparency = 0.82,

		Notification = "Dialog",
		NotificationTransparency = 0.08,
		Notification2 = "White",
		Notification2Transparency = 0.95,
		NotificationTitle = "Text",
		NotificationTitleTransparency = 0,
		NotificationSubtitle = "Text",
		NotificationSubtitleTransparency = 0.16,
		NotificationContent = "Text",
		NotificationContentTransparency = 0.22,
		NotificationSubtle = "Placeholder",
		NotificationDuration = "Primary",
		NotificationDurationTransparency = 0.15,
		NotificationBorder = "Outline",
		NotificationBorderTransparency = 0.84,
		NotificationCloseBackground = "Dialog",
		NotificationCloseIcon = "Text",

		DropdownTabBorder = "Outline",
		DropdownTabBackground = "Primary",
		DropdownBackground = "Dialog",

		LabelBackground = "Text",
		LabelBackgroundTransparency = 0.94,

		ViewportBackground = "ElementBackground",
		ViewportBackgroundTransparency = "ElementBackgroundTransparency",
	}
end
