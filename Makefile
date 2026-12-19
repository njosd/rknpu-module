# RKNPU out-of-tree kernel module and layered Panther X2 DT overlays.
#
# The three DT overlays are built independently, then consumed in this order:
#   1. rk3566-rknpu-overlay.dtbo          (Base Resource)
#   2. rk3566-rknpu-iommu-overlay.dtbo    (IOMMU)
#   3. rk3566-rknpu-opp-overlay.dtbo     (OPP/Devfreq)
#
# Supports cross-compilation and native builds.

KDIR ?= /lib/modules/$(shell uname -r)/build
ARCH ?= arm64

ifeq ($(shell uname -m),aarch64)
  CROSS_COMPILE ?=
else
  CROSS_COMPILE ?= aarch64-linux-gnu-
endif

# Override DTS_DIR when a board-owned DTS source directory is supplied by the system repository.
DTS_DIR ?= $(CURDIR)/dts
OVERLAY_NAMES := rk3566-rknpu-overlay rk3566-rknpu-iommu-overlay rk3566-rknpu-opp-overlay
OVERLAY_SRCS := $(addprefix $(DTS_DIR)/,$(addsuffix .dts,$(OVERLAY_NAMES)))
OVERLAY_DTBOS := $(addprefix $(DTS_DIR)/,$(addsuffix .dtbo,$(OVERLAY_NAMES)))
OVERLAY_PP := $(addsuffix .preprocessed,$(OVERLAY_SRCS))

.PHONY: all clean clean-module install dtbo install-dtbo

all:
	$(MAKE) ARCH=$(ARCH) CROSS_COMPILE=$(CROSS_COMPILE) -C $(KDIR) M=$(CURDIR) modules

clean: clean-module
	rm -f $(OVERLAY_PP) $(OVERLAY_DTBOS)

# Remove module build outputs without touching externally staged overlay outputs.
clean-module:
	$(MAKE) ARCH=$(ARCH) CROSS_COMPILE=$(CROSS_COMPILE) -C $(KDIR) M=$(CURDIR) clean

install:
	$(MAKE) ARCH=$(ARCH) CROSS_COMPILE=$(CROSS_COMPILE) -C $(KDIR) M=$(CURDIR) modules_install

dtbo: $(OVERLAY_DTBOS)

$(DTS_DIR)/%.dtbo: $(DTS_DIR)/%.dts
	cpp -nostdinc -I $(KDIR)/include -undef -x assembler-with-cpp $< -o $@.preprocessed
	dtc -@ -I dts -O dtb -o $@ $@.preprocessed
	rm -f $@.preprocessed

# Optional manual installation only; this target does not edit boot configuration.
install-dtbo: $(OVERLAY_DTBOS)
	install -D -m 644 $(DTS_DIR)/rk3566-rknpu-overlay.dtbo /boot/overlay-user/00-rk3566-rknpu-base.dtbo
	install -D -m 644 $(DTS_DIR)/rk3566-rknpu-iommu-overlay.dtbo /boot/overlay-user/10-rk3566-rknpu-iommu.dtbo
	install -D -m 644 $(DTS_DIR)/rk3566-rknpu-opp-overlay.dtbo /boot/overlay-user/20-rk3566-rknpu-opp.dtbo
