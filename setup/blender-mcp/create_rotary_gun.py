"""Create a stylized rotary-barrel gun (Gatling / minigun) in Blender."""
import bpy
import math
from mathutils import Vector

# Default Blender cylinder axis is +Z. This rotation points it along +Y (muzzle forward).
Y_AXIS = (math.pi / 2, 0, 0)


def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for block in bpy.data.meshes:
        if block.users == 0:
            bpy.data.meshes.remove(block)
    for block in bpy.data.materials:
        if block.users == 0:
            bpy.data.materials.remove(block)


def make_material(name, base_color, metallic=0.85, roughness=0.35):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def assign_material(obj, mat):
    if obj.data.materials:
        obj.data.materials[0] = mat
    else:
        obj.data.materials.append(mat)


def add_cylinder(name, radius, depth, location, rotation=Y_AXIS, vertices=32):
    bpy.ops.mesh.primitive_cylinder_add(
        radius=radius,
        depth=depth,
        location=location,
        rotation=rotation,
        vertices=vertices,
    )
    obj = bpy.context.active_object
    obj.name = name
    return obj


def add_cylinder_between(name, radius, start, end, vertices=16):
    start = Vector(start)
    end = Vector(end)
    direction = end - start
    length = direction.length
    if length < 1e-6:
        raise ValueError(f"{name}: start and end are the same point")
    mid = (start + end) / 2
    rotation = direction.to_track_quat("Z", "Y").to_euler()
    return add_cylinder(name, radius, length, mid, rotation, vertices)


def add_box(name, size, location, rotation=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=location, rotation=rotation)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (size[0] / 2, size[1] / 2, size[2] / 2)
    bpy.ops.object.transform_apply(scale=True)
    return obj


def add_torus(name, major_radius, minor_radius, location, rotation=Y_AXIS):
    bpy.ops.mesh.primitive_torus_add(
        major_radius=major_radius,
        minor_radius=minor_radius,
        location=location,
        rotation=rotation,
        major_segments=48,
        minor_segments=16,
    )
    obj = bpy.context.active_object
    obj.name = name
    return obj


def parent_keep_world(obj, parent):
    world_matrix = obj.matrix_world.copy()
    obj.parent = parent
    obj.matrix_world = world_matrix


def build_rotary_gun():
    clear_scene()

    mat_steel = make_material("Steel", (0.22, 0.24, 0.26))
    mat_dark = make_material("DarkSteel", (0.08, 0.09, 0.10), metallic=0.9, roughness=0.45)
    mat_brass = make_material("Brass", (0.72, 0.55, 0.20), metallic=0.95, roughness=0.25)
    mat_rubber = make_material("Rubber", (0.03, 0.03, 0.03), metallic=0.0, roughness=0.85)

    gun_root = bpy.data.objects.new("RotaryGun", None)
    bpy.context.collection.objects.link(gun_root)

    barrel_cluster = bpy.data.objects.new("BarrelCluster", None)
    barrel_cluster.location = (0, 0.18, 0)
    barrel_cluster.parent = gun_root
    bpy.context.collection.objects.link(barrel_cluster)

    num_barrels = 6
    cluster_radius = 0.095
    barrel_radius = 0.028
    barrel_start_y = 0.18
    barrel_length = 1.15
    barrel_center_y = barrel_start_y + barrel_length / 2
    barrel_end_y = barrel_start_y + barrel_length

    for i in range(num_barrels):
        angle = (2 * math.pi * i) / num_barrels
        x = cluster_radius * math.cos(angle)
        z = cluster_radius * math.sin(angle)
        barrel = add_cylinder(
            f"Barrel_{i + 1}",
            barrel_radius,
            barrel_length,
            (x, barrel_center_y, z),
            Y_AXIS,
            vertices=20,
        )
        parent_keep_world(barrel, barrel_cluster)
        assign_material(barrel, mat_steel)

    hub = add_cylinder("BarrelHub", 0.075, 0.22, (0, barrel_start_y + 0.08, 0), Y_AXIS, vertices=48)
    parent_keep_world(hub, barrel_cluster)
    assign_material(hub, mat_dark)

    front_ring = add_torus(
        "FrontBarrelRing",
        cluster_radius + barrel_radius * 0.55,
        0.018,
        (0, barrel_end_y - 0.03, 0),
        Y_AXIS,
    )
    parent_keep_world(front_ring, barrel_cluster)
    assign_material(front_ring, mat_dark)

    mid_ring = add_torus(
        "MidBarrelRing",
        cluster_radius + barrel_radius * 0.45,
        0.015,
        (0, barrel_start_y + 0.42, 0),
        Y_AXIS,
    )
    parent_keep_world(mid_ring, barrel_cluster)
    assign_material(mid_ring, mat_steel)

    shroud = add_cylinder(
        "BarrelShroud",
        0.145,
        0.62,
        (0, barrel_start_y + 0.38, 0),
        Y_AXIS,
        vertices=48,
    )
    shroud.parent = gun_root
    assign_material(shroud, mat_dark)

    receiver = add_box("Receiver", (0.30, 0.36, 0.24), (0, -0.02, 0))
    receiver.parent = gun_root
    assign_material(receiver, mat_steel)

    motor_housing = add_cylinder("MotorHousing", 0.13, 0.32, (0, -0.34, 0), Y_AXIS, vertices=48)
    motor_housing.parent = gun_root
    assign_material(motor_housing, mat_dark)

    rear_cap = add_cylinder("RearCap", 0.10, 0.07, (0, -0.53, 0), Y_AXIS, vertices=32)
    rear_cap.parent = gun_root
    assign_material(rear_cap, mat_brass)

    feed_chute = add_box("AmmoFeed", (0.10, 0.28, 0.18), (0, 0.02, 0.20), (0.30, 0, 0))
    feed_chute.parent = gun_root
    assign_material(feed_chute, mat_steel)

    for side, x_sign in (("L", -1), ("R", 1)):
        grip = add_cylinder_between(
            f"Grip_{side}",
            0.038,
            (x_sign * 0.11, 0.0, -0.10),
            (x_sign * 0.13, -0.06, -0.24),
            vertices=16,
        )
        grip.parent = gun_root
        assign_material(grip, mat_rubber)

    trigger_guard = add_torus(
        "TriggerGuard",
        0.055,
        0.010,
        (0, 0.04, -0.11),
        (math.pi / 2, 0, 0),
    )
    trigger_guard.parent = gun_root
    assign_material(trigger_guard, mat_steel)

    trigger = add_box("Trigger", (0.018, 0.035, 0.06), (0, 0.02, -0.10))
    trigger.parent = gun_root
    assign_material(trigger, mat_dark)

    side_plate_l = add_box("SidePlate_L", (0.015, 0.24, 0.16), (-0.16, -0.02, 0))
    side_plate_l.parent = gun_root
    assign_material(side_plate_l, mat_dark)

    side_plate_r = add_box("SidePlate_R", (0.015, 0.24, 0.16), (0.16, -0.02, 0))
    side_plate_r.parent = gun_root
    assign_material(side_plate_r, mat_dark)

    mount_pivot = Vector((0, -0.38, -0.14))
    mount_base = add_box("MountBase", (0.18, 0.14, 0.05), mount_pivot)
    mount_base.parent = gun_root
    assign_material(mount_base, mat_steel)

    leg_top = mount_pivot + Vector((0, 0, -0.03))
    foot_points = [
        Vector((0.28, -0.46, -0.52)),
        Vector((-0.28, -0.46, -0.52)),
        Vector((0.0, -0.30, -0.58)),
    ]
    for i, foot in enumerate(foot_points, start=1):
        leg = add_cylinder_between(f"TripodLeg_{i}", 0.022, leg_top, foot, vertices=12)
        leg.parent = gun_root
        assign_material(leg, mat_steel)

    barrel_cluster.rotation_euler = (0, 0, 0)
    barrel_cluster.keyframe_insert(data_path="rotation_euler", frame=1)
    barrel_cluster.rotation_euler = (0, math.radians(360), 0)
    barrel_cluster.keyframe_insert(data_path="rotation_euler", frame=120)

    scene = bpy.context.scene
    scene.frame_start = 1
    scene.frame_end = 120
    scene.render.fps = 24

    bpy.ops.object.camera_add(location=(1.8, 0.55, 0.95), rotation=(math.radians(68), 0, math.radians(92)))
    cam = bpy.context.active_object
    cam.name = "Camera"
    scene.camera = cam

    bpy.ops.object.light_add(type="AREA", location=(1.4, 1.0, 1.8))
    key = bpy.context.active_object
    key.data.energy = 800
    key.data.size = 2.0

    bpy.ops.object.light_add(type="AREA", location=(-1.6, -0.3, 0.9))
    fill = bpy.context.active_object
    fill.data.energy = 250
    fill.data.size = 3.0

    bpy.ops.object.empty_add(type="PLAIN_AXES", location=(0, 0.45, 0))
    target = bpy.context.active_object
    target.name = "FocusTarget"
    track = cam.constraints.new(type="TRACK_TO")
    track.target = target
    track.track_axis = "TRACK_NEGATIVE_Z"
    track.up_axis = "UP_Y"

    for obj in bpy.data.objects:
        obj.select_set(False)
    gun_root.select_set(True)
    bpy.context.view_layer.objects.active = gun_root

    return gun_root.name


result_name = build_rotary_gun()
output_path = "/Users/anhle/work-station/agents-setup/setup/blender-mcp/rotary_gun.blend"
bpy.ops.wm.save_as_mainfile(filepath=output_path)
print(f"Saved rotary gun scene: {output_path} (root: {result_name})")
