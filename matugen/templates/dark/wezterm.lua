return {
    colors = {
        background = "{{colors.background.dark.hex}}",
        foreground = "{{colors.on_surface.dark.hex}}",
        cursor_bg = "{{colors.on_surface.dark.hex}}",
        cursor_border = "{{colors.on_surface.dark.hex}}",
        cursor_fg = "{{colors.on_surface_variant.dark.hex}}",
        selection_bg = "{{colors.secondary_fixed_dim.dark.hex}}",
        selection_fg = "{{colors.on_secondary.dark.hex}}",
        split = "{{colors.secondary_fixed_dim.dark.hex}}",
        ansi = {
            "{{ colors.on_surface.dark.hex }}",
            "{{ colors.on_surface.dark.hex | saturate: 70.0, hsl }}",
            "{{ colors.secondary.dark.hex | saturate: 20.0, hsl }}",
            "{{ colors.tertiary.dark.hex | saturate: 15.0, hsl }}",
            "{{ colors.primary.dark.hex }}",
            "{{ colors.tertiary.dark.hex }}",
            "{{ colors.on_secondary_container.dark.hex | saturate: 20.0, hsl }}",
            "{{ colors.on_surface_variant.dark.hex }}"
        },
        brights = {
            "{{ colors.outline.dark.hex }}",
            "{{ colors.surface_tint.dark.hex | saturate: 15.0, hsl }}",
            "{{ colors.secondary.dark.hex | saturate: 20.0, hsl }}",
            "{{ colors.tertiary.dark.hex | saturate: 15.0, hsl }}",
            "{{ colors.primary.dark.hex }}",
            "{{ colors.tertiary.dark.hex }}",
            "{{ colors.on_primary_container.dark.hex | saturate: 10.0, hsl }}",
            "{{ colors.on_surface.dark.hex }}"
        }
    }
}