shader_type canvas_item;

uniform vec4 replace_color: source_color = vec4(0.412, 0.416, 0.416, 1);
uniform vec4 team_color: source_color = vec4(1, 1, 1, 1);
uniform float tolerance = 0.02;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (distance(c, replace_color) < tolerance) {
		c.rgb = team_color.rgb;
	}
	COLOR = c;
}