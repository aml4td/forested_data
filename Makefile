# Model results for the forested classification data.
#
#   make                 # build all missing / out-of-date results (serial; hours)
#   make trees           # one group: linear nonlinear trees ensembles nnet demos
#   make compares        # model comparisons (R/compare-<key>.R)
#   make results/forested_xgb_res.RData   # one model
#   make data            # rebuild processed-data/ (needs CENSUS_API_KEY)
#   make env             # install packages from rproj.lock (rig proj sync)
#   make check           # naming / size checks (R/qc_names.R)
#   make packages        # save + print the packages in rproj.lock (R/lock-packages.R)
#   make list            # show keys, scripts, and result files
#
# * Packages come from the rig project library (.rvenv/lib, see rproj.toml).
#   The committed .Renviron points R at it, so R CMD BATCH uses it too.
# * Scripts live in R/ and run from the repo root. Each script's .Rout log is
#   written to results/ (processed-data/ for the data scripts).
# * Comparison scripts map to R/compare-<key>.R and
#   results/forested_<key>_results.RData (+ forested_<key>_compare.RData).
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

LINEAR    := logistic glmnet pls svm_linear
NONLINEAR := nb fda knn svm_nonlinear
TREES     := cart c5 c5rules cit obl
ENSEMBLES := cart_bag rf rf_obl ert bart crf xgb lgb ctb c5_boost c5rules_boost rbe 
NNET      := mlp resnet autoint saint tabicl tabnet tabpfn
COMPARES  := linear nonlinear trees nnet ensembles
DEMOS     := interactions split_examples loss_examples penalized c5_weights icl_grid pfn_grid bag_complexity tabpfn_ens

MODEL_KEYS := $(LINEAR) $(NONLINEAR) $(TREES) $(ENSEMBLES) $(NNET)

# Keys whose script saves a workflow set (forested_<key>_res_set)
SET_KEYS := logistic obl mlp resnet pls svm_linear svm_nonlinear

script_name = $(subst _,-,$(1))
model_file = $(RESULTS)/forested_$(1)_$(if $(filter $(1),$(SET_KEYS)),res_set,res).RData
demo_file = $(RESULTS)/forested_$(1).RData
model_files = $(foreach k,$(1),$(call model_file,$(k)))
demo_files = $(foreach k,$(1),$(call demo_file,$(k)))
compare_file = $(RESULTS)/forested_$(1)_results.RData
compare_files = $(foreach k,$(1),$(call compare_file,$(k)))

# Models each comparison script loads. Add ensemble models to COMPARE_ensembles
# as R/compare-ensembles.R starts loading them.
COMPARE_linear    := logistic glmnet pls svm_linear
COMPARE_nonlinear := nb fda knn svm_nonlinear
COMPARE_trees     := cart c5 c5rules cit obl
COMPARE_nnet      := autoint mlp resnet saint tabicl tabnet tabpfn
COMPARE_ensembles := cart_bag rf rf_obl ert bart crf xgb lgb ctb c5_boost c5rules_boost rbe

# Earlier comparisons each comparison script loads
PRIOR_nonlinear := linear
PRIOR_trees     := linear nonlinear
PRIOR_nnet      := linear nonlinear trees
PRIOR_ensembles := linear nonlinear trees nnet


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

.PHONY: all models compares $(GROUPS) \
  data env check packages list help

all: models demos compares
models: $(call model_files,$(MODEL_KEYS))

# Each group also builds its comparison, which needs the earlier comparisons
# (e.g. `make trees` also builds the linear and nonlinear comparisons).
linear: $(call model_files,$(LINEAR)) $(call compare_file,linear)
nonlinear: $(call model_files,$(NONLINEAR)) $(call compare_file,nonlinear)
trees: $(call model_files,$(TREES)) $(call compare_file,trees)
ensembles: $(call model_files,$(ENSEMBLES)) $(call compare_file,ensembles)
nnet: $(call model_files,$(NNET)) $(call compare_file,nnet)
demos: $(call demo_files,$(DEMOS))
compares: $(call compare_files,$(COMPARES))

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

# Saves the full lock_packages() tibble as forested_packages and the
# environment (OS, R version, ...) as forested_platform in
# results/forested_packages.RData, and prints a markdown table of the packages
# in rproj.toml.
packages:
	@$(RSCRIPT) R/lock-packages.R

list:
	@$(foreach k,$(MODEL_KEYS),printf '%-15s R/%-26s %s\n' "$(k)" "model-$(call script_name,$(k)).R" "$(call model_file,$(k))";)
	@$(foreach k,$(DEMOS),printf '%-15s R/%-26s %s\n' "$(k)" "demo-$(call script_name,$(k)).R" "$(call demo_file,$(k))";)
	@$(foreach k,$(COMPARES),printf '%-15s R/%-26s %s\n' "$(k)" "compare-$(call script_name,$(k)).R" "$(call compare_file,$(k))";)

help:
	@sed -n '2,11p' Makefile | sed 's/^# \{0,1\}//'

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

# Comparison scripts also save forested_<key>_compare.RData
define compare_rule
$(call compare_file,$(1)): R/compare-$(call script_name,$(1)).R R/setup.R \
  $(call model_files,$(COMPARE_$(1))) $(call compare_files,$(PRIOR_$(1))) | $(DATA)
	$$(call timed_run,$$<,$$(call rout,$$<))
endef

$(foreach k,$(COMPARES),$(eval $(call compare_rule,$(k))))

# These scripts source R/recipes-linear.R, which loads forested_int_form from
# the interactions demo
$(call model_file,logistic) $(call model_file,glmnet) $(call model_file,pls) \
  $(call model_file,svm_linear): R/recipes-linear.R $(call demo_file,interactions)
