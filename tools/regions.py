"""UCES00044 v1.00. Each row guards a range before any hook is installed."""

# Runtime address, byte count and original CRC32.
REGIONS = (
    (0x08807C6C, 0x02C, 0x4B021E3D),  # Presentation callback
    (0x0882C674, 0x48C, 0xAE2C1C71),  # Scene groups and frustum checks
    (0x0882EA64, 0x0CC, 0x047206AB),  # Visible groups
    (0x0883E884, 0x1D8, 0x2CC95C8B),  # Light positions
    (0x08840A5C, 0x3AC, 0xBBB5718B),  # Record vertex transfers
    (0x08840EC0, 0x1A4, 0x34F1F075),  # Command packets
    (0x08841144, 0x008, 0x411167BA),  # World capture
    (0x0884150C, 0x16C, 0x83E0A733),  # Matrix writes
    (0x08845020, 0x2D8, 0xDBA07A86),  # Normal conversion
    (0x08845DD8, 0x280, 0xDD40A32B),  # Model geometry
    (0x088460A8, 0x008, 0x43348FCE),  # Skin capture
    (0x088460DC, 0x198, 0xCFEB6D8C),  # Bone palette
    (0x08847B88, 0x204, 0xE2DA30CD),  # Strip visibility
    (0x08848464, 0x070, 0xB6DB3CAA),  # Strip caller
    (0x0884B290, 0x008, 0xE6403429),  # Shadow caster
    (0x088500E0, 0x19C, 0x066DDEAA),  # Morphs
    (0x08854DD4, 0x008, 0x3E280728),  # Draw phase
    (0x08859090, 0x008, 0x407B0ED0),  # Logic timer
    (0x08863170, 0x010, 0xAA4D9FD7),  # Queue checks
    (0x08863270, 0x040, 0x808F2046),  # Actor pass
    (0x08865C90, 0x028, 0x92E3E621),  # Display call
    (0x08866C28, 0x014, 0xFC91D1F7),  # GE entry
    (0x08866D50, 0x2E8, 0xECC15507),  # Frame presentation
    (0x08869CF8, 0x664, 0x581019D0),  # Camera capture
    (0x0886BBF0, 0x264, 0x1DA27195),  # List submission
    (0x0886F1B0, 0x2C0, 0x8DB79D88),  # Frame state
    (0x0886F718, 0x22C, 0x4BA7FD67),  # Clear call sites
    (0x0887B740, 0x008, 0x4F676D46),  # Simulation step
    (0x08A1DA14, 0x1DC, 0xFD9E8DD7),  # Collision filter
    (0x08A1E814, 0x224, 0x79CDD99F),  # Collision handler A
    (0x08A1EBA8, 0x234, 0x1D324910),  # Collision handler B
    (0x08A8BA58, 0x810, 0xE0946891),  # Draw commands
    (0x08B248E0, 0x3EC, 0xC9C1DA04),  # Collision traversal
)
