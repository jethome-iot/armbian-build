// SPDX-License-Identifier: GPL-2.0-or-later
// Re-enable the eDP CRTC after fbcon takeover to stop VOP2 POST_BUF_EMPTY.
#include <drm/drm.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>

static void request(int fd, unsigned long op, void *arg)
{
	if (ioctl(fd, op, arg) < 0) {
		perror("DRM ioctl");
		exit(EXIT_FAILURE);
	}
}

static void set_active(int fd, uint32_t id, uint32_t prop, uint64_t value)
{
	uint32_t count = 1;
	struct drm_mode_atomic commit = {
		.flags = DRM_MODE_ATOMIC_ALLOW_MODESET | DRM_MODE_ATOMIC_TEST_ONLY,
		.count_objs = 1,
		.objs_ptr = (uintptr_t)&id,
		.count_props_ptr = (uintptr_t)&count,
		.props_ptr = (uintptr_t)&prop,
		.prop_values_ptr = (uintptr_t)&value,
	};

	request(fd, DRM_IOCTL_MODE_ATOMIC, &commit);
	commit.flags = DRM_MODE_ATOMIC_ALLOW_MODESET;
	request(fd, DRM_IOCTL_MODE_ATOMIC, &commit);
}

int main(int argc, char **argv)
{
	struct drm_set_client_cap cap = { .capability = DRM_CLIENT_CAP_ATOMIC, .value = 1 };
	struct drm_mode_obj_get_properties obj = { .obj_type = DRM_MODE_OBJECT_CRTC };
	uint32_t props[128];
	uint64_t values[128];

	if (argc != 3)
		return 2;
	int fd = open(argv[1], O_RDWR);
	if (fd < 0) {
		perror(argv[1]);
		return 1;
	}
	request(fd, DRM_IOCTL_SET_CLIENT_CAP, &cap);
	obj.obj_id = strtoul(argv[2], NULL, 10);
	obj.count_props = sizeof(props) / sizeof(props[0]);
	obj.props_ptr = (uintptr_t)props;
	obj.prop_values_ptr = (uintptr_t)values;
	request(fd, DRM_IOCTL_MODE_OBJ_GETPROPERTIES, &obj);
	if (obj.count_props > sizeof(props) / sizeof(props[0]))
		return 1;
	for (unsigned int i = 0; i < obj.count_props; i++) {
		struct drm_mode_get_property prop = { .prop_id = props[i] };

		request(fd, DRM_IOCTL_MODE_GETPROPERTY, &prop);
		if (strcmp(prop.name, "ACTIVE"))
			continue;
		if (values[i]) {
			set_active(fd, obj.obj_id, props[i], 0);
			usleep(300000);
			set_active(fd, obj.obj_id, props[i], 1);
		}
		return 0;
	}
	fprintf(stderr, "Missing CRTC ACTIVE property\n");
	return 1;
}
