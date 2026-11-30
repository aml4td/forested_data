# Model results for the forested classification data.
#
#   make                 # build all missing / out-of-date results (serial; hours)
#   make trees           # one group: linear nonlinear trees ensembles nnet demos
#   make results/forested_xgb_res.RData   # one model
#   make compare         # combined workflow set (R/summary.R)
#   make data            # rebuild processed-data/ (needs CENSUS_API_KEY)
#   make env             # install packages from rproj.lock (rig proj sync)
#   make check           # naming / size checks (R/qc_names.R)
#   make list            # show keys, scripts, and result files
#
# * Packages come from the rig project library (.rvenv/lib, see rproj.toml).
#   The committed .Renviron points R at it, so R CMD BATCH uses it too.
# * Scripts live in R/ and run from the repo root. Each script's .Rout log is
#   written to results/ (processed-data/ for the data scripts).
# * A model key maps to R/model-<key with hyphens>.R and
#   results/forested_<key>_res.RData (or _res_set.RData for the keys in
#   SET_KEYS). Demos map to R/demo-<key>.R and results/forested_<key>.RData.
# * Serial on purpose (.NOTPARALLEL): each script starts its own mirai daemons
#   and the torch scripts share the GPU.
# * processed-data/forested_data.RData is an order-only prerequisite (|): it is
#   built only when missing or via `make data`, never because of timestamps,
#   since rebuilding needs the census API.
# * After a cosmetic edit to R/setup.R: make --old-file=R/setup.R
# * Each run appends start, end, elapsed time, and exit status to timings.log.

# The project's R wrapper (from rig proj sync) pins the R version in rproj.toml;
# plain `R` is whatever version is the system default
R_BIN ?= .rvenv/bin/R
RSCRIPT ?= .rvenv/bin/Rscript
R_CMD ?= $(R_BIN) CMD BATCH --no-save --no-restore

RESULTS := results

DATA := processed-data/forested_data.RData
PLOT_SF := processed-data/forested_plot_sf.RData

# ------------------------------------------------------------------------------
# Keys

LINEAR    := logistic glmnet pls
NONLINEAR := nb fda knn svm
TREES     := cart c5 c5rules cit obl
ENSEMBLES := cart_bag rf rf_obl ert bart crf xgb lgb ctb c5_boost c5rules_boost rbe xrf
NNET      := mlp resnet autoint saint tabicl tabnet tabpfn
DEMOS     := interactions split_examples loss_examples penalized c5_weights icl_grid pfn_grid

MODEL_KEYS := $(LINEAR) $(NONLINEAR) $(TREES) $(ENSEMBLES) $(NNET)

# Keys whose script saves a workflow set (forested_<key>_res_set)
SET_KEYS := logistic obl mlp resnet pls svm

script_name = $(subst _,-,$(1))
model_file = $(RESULTS)/forested_$(1)_$(if $(filter $(1),$(SET_KEYS)),res_set,res).RData
demo_file = $(RESULTS)/forested_$(1).RData
model_files = $(foreach k,$(1),$(call model_file,$(k)))
demo_files = $(foreach k,$(1),$(call demo_file,$(k)))

COMPARE := $(RESULTS)/forested_all_compare.RData

# ------------------------------------------------------------------------------
# Running a script

# $(1) = the R script, $(2) = its .Rout log. Only timestamped start/finish
# lines are printed; R's output goes to the .Rout. Each run is also appended to
# timings.log.
STAMP := date "+%Y-%m-%d %H:%M:%S"

define timed_run
@start=$$(date +%s); \
start_dt=$$($(STAMP)); \
echo "$$start_dt starting $(notdir $(1))"; \
$(R_CMD) $(1) $(2); \
status=$$?; \
end_dt=$$($(STAMP)); \
elapsed=$$(($$(date +%s) - start)); \
hms=$$(printf '%02d:%02d:%02d' $$((elapsed / 3600)) $$((elapsed % 3600 / 60)) $$((elapsed % 60))); \
printf '%s  %s  %s  exit=%d  %s\n' "$$start_dt" "$$end_dt" "$$hms" $$status "$(1)" >> timings.log; \
if [ $$status -ne 0 ]; then \
  echo "$$end_dt FAILED $(notdir $(1)) after $$hms (see $(2))"; \
  exit $$status; \
fi; \
echo "$$end_dt finished $(notdir $(1)) in $$hms"
endef

# Logs for result scripts go next to their results; data scripts log to
# processed-data/
rout = $(RESULTS)/$(notdir $(1:.R=.Rout))
data_rout = processed-data/$(notdir $(1:.R=.Rout))

# ------------------------------------------------------------------------------
# Targets

GROUPS := linear nonlinear trees ensembles nnet demos

.PHONY: all models $(GROUPS) compare \
  data env check list help

all: models demos compare
models: $(call model_files,$(MODEL_KEYS))

linear: $(call model_files,$(LINEAR))
nonlinear: $(call model_files,$(NONLINEAR))
trees: $(call model_files,$(TREES))
ensembles: $(call model_files,$(ENSEMBLES))
nnet: $(call model_files,$(NNET))
demos: $(call demo_files,$(DEMOS))
compare: $(COMPARE)

data:
	$(call timed_run,R/forested_data.R,$(call data_rout,R/forested_data.R))
	$(call timed_run,R/forested_plot_sf.R,$(call data_rout,R/forested_plot_sf.R))

$(DATA):
	$(call timed_run,R/forested_data.R,$(call data_rout,R/forested_data.R))

$(PLOT_SF):
	$(call timed_run,R/forested_plot_sf.R,$(call data_rout,R/forested_plot_sf.R))

# catboost's binary tarball fails R's staged-install path check
# catboost isn't on CRAN. Its macOS binary fails R's staged-install path check,
# and rig has no way to pass --no-staged-install, so it's installed here rather
# than through rproj.toml (macOS only; only R/model-ctb.R needs it). --inexact
# keeps rig from removing it, since it's not in rproj.lock.
CATBOOST_URL := https://github.com/catboost/catboost/releases/download/v1.2.10/catboost-R-darwin-universal2-1.2.10.tgz
CATBOOST_SHA256 := 92a94161882df6b17ad00df888a65812c77e73f2e7084682870538efca8ed790

# torch downloads libtorch/lantern into its package directory after install.
env:
	rig proj sync --inexact
ifeq ($(shell uname -s),Darwin)
	@if ! $(RSCRIPT) -e 'quit(status = !requireNamespace("catboost", quietly = TRUE))'; then \
	  tmp=$$(mktemp -d); \
	  curl -fsSL -o $$tmp/catboost.tgz $(CATBOOST_URL) && \
	  echo "$(CATBOOST_SHA256)  $$tmp/catboost.tgz" | shasum -a 256 -c - && \
	  $(R_BIN) CMD INSTALL --no-staged-install -l .rvenv/lib $$tmp/catboost.tgz; \
	  status=$$?; rm -rf $$tmp; exit $$status; \
	fi
endif
	$(RSCRIPT) -e 'if (!torch::torch_is_installed()) { torch::install_torch() }'

check:
	$(RSCRIPT) R/qc_names.R

list:
	@$(foreach k,$(MODEL_KEYS),printf '%-15s R/%-26s %s\n' "$(k)" "model-$(call script_name,$(k)).R" "$(call model_file,$(k))";)
	@$(foreach k,$(DEMOS),printf '%-15s R/%-26s %s\n' "$(k)" "demo-$(call script_name,$(k)).R" "$(call demo_file,$(k))";)

help:
	@sed -n '2,10p' Makefile | sed 's/^# \{0,1\}//'

.NOTPARALLEL:
.DELETE_ON_ERROR:

# One rule per model and demo, generated from the key lists
define model_rule
$(call model_file,$(1)): R/model-$(call script_name,$(1)).R R/setup.R | $(DATA)
	$$(call timed_run,$$<,$$(call rout,$$<))
endef

define demo_rule
$(call demo_file,$(1)): R/demo-$(call script_name,$(1)).R R/setup.R | $(DATA)
	$$(call timed_run,$$<,$$(call rout,$$<))
endef

$(foreach k,$(MODEL_KEYS),$(eval $(call model_rule,$(k))))
$(foreach k,$(DEMOS),$(eval $(call demo_rule,$(k))))

$(COMPARE): R/summary.R $(call model_files,$(MODEL_KEYS))
	$(call timed_run,$<,$(call rout,$<))

# These scripts source R/recipes-linear.R, which loads forested_int_form from
# the interactions demo
$(call model_file,logistic) $(call model_file,glmnet) $(call model_file,pls): R/recipes-linear.R $(call demo_file,interactions)
