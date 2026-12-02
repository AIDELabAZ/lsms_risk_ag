* Project: LSMS Risk Ag
* Created on: Jan 2024
* Created by: jdm
* Edited on: 2 dec 2026
* Edited by: codex
* Stata v.18.5

* does
	* establishes an identical workspace between users
	* sets globals that define absolute paths
	* serves as the starting point to find any do-file, dataset or output
	* runs all do-files needed for data work
	* loads any user written packages needed for analysis

* assumes
	* access to all data and code

* TO DO:
	* add run time 


************************************************************************
**# 0 - setup
************************************************************************

* select the master-file stage
	args			stage repetitions source_root code_root cluster_unit
	if "`stage'" == "" local stage all
	if !inlist("`stage'", "all", "prepare", "mwi", "eth", "nga", "validate") & ///
			!inlist("`stage'", "analysis", "analysis_eth", "analysis_mwi", ///
			"analysis_nga", "analysis_audit") exit 198

* set $pack to 0 to skip package installation
	global 			pack 	0
* specify the stata version in use
	global			stataVersion 18
	version			$stataVersion

************************************************************************
**## 0.1 - Create user specific paths
************************************************************************

* Define root folder globals

if `"`c(username)'"' == "jdmichler" {
        global 		code  	"C:/Users/jdmichler/git/AIDELabAZ/lsms_risk_ag"
		global 		data	"C:/Users/jdmichler/OneDrive - University of Arizona/weather_and_agriculture"
    }
if `"`c(username)'"' == "jdmic" {
        global 		code  	"C:/Users/jdmic/git/lsms_risk_ag"
		global 		data	"C:/Users/jdmic/OneDrive - University of Arizona/weather_and_agriculture"
    }
if `"`c(username)'"' == "aljos" {
        global 		code  	"C:/Users/aljos/git/lsms_risk_ag"
		global 		data	"C:/Users/aljos/OneDrive - University of Arizona/weather_and_agriculture"
    }	

if `"`c(username)'"' == "rbrnhm" {
        global 		code  	"C:/Users/rbrnhm/GitHub/LSMS_risk_ag"
		global 		data	"C:/Users/rbrnhm/OneDrive - University of Arizona/weather_and_agriculture"
    }	
	 

* use the calling worktree explicitly for the estimator comparison
	if strmatch("`stage'", "analysis*") {
		if `"`code_root'"' == "" {
			display as error "supply the analysis worktree as the fourth master argument"
			exit 198
		}
		global			code `"`code_root'"'
		confirm file		"$code/projectdo.do"
		if "`repetitions'" == "" local repetitions 0
		if "`cluster_unit'" == "" local cluster_unit household
		if !inlist("`cluster_unit'", "household", "ea") exit 198
		global			task4_cluster `cluster_unit'
	}

* freeze the historical inputs and isolate regenerated outputs
	if "`repetitions'" == "" local repetitions 1000
	global			bootstrap_reps `repetitions'
	if $bootstrap_reps < 0 | $bootstrap_reps != floor($bootstrap_reps) exit 198
	if `"`source_root'"' == "" {
		local			source_root = subinstr("$data", "/OneDrive - University of Arizona/", "/Dropbox/", 1)
	}
	global			thesis_source `"`source_root'"'
	global			panel_inputs "$thesis_source/lsms_risk_ag_data/merged_data"
	if "`stage'" == "prepare" global panel_inputs "$data/lsms_risk_ag_data/merged_data"
	global			result_suffix "_replication"
	if $bootstrap_reps < 1000 global result_suffix "_diagnostic"
	set more off
************************************************************************
**## 0.2 - Check if any required packages are installed:
************************************************************************

* install packages if global is set to 1
if $pack == 1 {
	
	* for packages/commands, make a local containing any required packages
    * temporarily set delimiter to ; so can break the line
    #delimit ;		
	loc userpack = "blindschemes mdesc estout distinct winsor2 unique 
                    palettes catplot colrspace carryforward missings 
                    coefplot ivreg2 ranktest xtivreg2" ;
    #delimit cr
	
	* install packages that are on ssc	
		foreach package in `userpack' {
			capture : which `package', all
			if (_rc) {
				capture window stopbox rusure "You are missing some packages." "Do you want to install `package'?"
				if _rc == 0 {
					capture ssc install `package', replace
					if (_rc) {
						window stopbox rusure `"This package is not on SSC. Do you want to proceed without it?"'
					}
				}
				else {
					exit 199
				}
			}
		}

	* install -weather- package
		net install WeatherConfig, ///
		from(https://jdavidm.github.io/) replace

	* install -xfill and dm89_1 - packages
		net install xfill, 	replace from(https://www.sealedenvelope.com/)
		
	* update all ado files
		ado update, update

	* set graph and Stata preferences
		set scheme plotplain, perm
		set more off
}

* run the corrected analysis from the accepted panels using task-specific names
	if strmatch("`stage'", "analysis*") {
		which			xtivreg2
		which			ivreg2
		which			ranktest
		global			task4_reference "$data/lsms_risk_ag_data/results"
		global			task4_output "$data/lsms_risk_ag_data/results"
		global			task4_logs "$data/lsms_risk_ag_data/regression_data/logs"
		do			"$code/replication/regressions.do" task4
		foreach cc in eth mwi nga {
			if !inlist("`stage'", "analysis", "analysis_`cc'") ///
					& !("`stage'" == "analysis_audit" & "`cc'" == "nga") continue
			confirm file		"$task4_reference/`cc'_results_replication.dta"
			do			"$code/replication/all_models_`cc'.do" `stage'
		}
		exit
	}

* record preparation runs outside the repository
	global			logout "$data/lsms_risk_ag_data/regression_data/logs"
	cap log close
	log using		"$logout/projectdo_`stage'", append
	set more off
	set scheme plotplain

************************************************************************
**# 1 - run weather data cleaning .do file
************************************************************************


************************************************************************
**# 2 - run household data cleaning .do files and merge with weather data
************************************************************************


* rebuilding from the later harmonized base is an explicit separate stage
	if "`stage'" == "prepare" {
* rebuild country panels from authorized harmonized and processed weather inputs
		do			"$code/ethiopia/wave_1/2011_sect7_pp.do"
		do			"$code/ethiopia/wave_1/2011_sect4_com.do"
		do			"$code/ethiopia/wave_1/2011_iv_vars.do"
		do			"$code/ethiopia/wave_1/2011_merge.do"
		do			"$code/ethiopia/wave_2/2013_sect7_pp.do"
		do			"$code/ethiopia/wave_2/2013_sect4_com.do"
		do			"$code/ethiopia/wave_2/2013_iv_vars.do"
		do			"$code/ethiopia/wave_2/2013_merge.do"
		do			"$code/ethiopia/wave_3/2015_sect7_pp.do"
		do			"$code/ethiopia/wave_3/2015_sect4_com.do"
		do			"$code/ethiopia/wave_3/2015_iv_vars.do"
		do			"$code/ethiopia/wave_3/2015_merge.do"
		do			"$code/ethiopia/wave_4/2018_sect7_pp.do"
		do			"$code/ethiopia/wave_4/2018_sect4_com.do"
		do			"$code/ethiopia/wave_4/2018_iv_vars.do"
		do			"$code/ethiopia/wave_4/2018_merge.do"
		do			"$code/ethiopia/wave_5/2021_sect7_pp.do"
		do			"$code/ethiopia/wave_5/2021_sect4_com.do"
		do			"$code/ethiopia/wave_5/2021_iv_vars.do"
		do			"$code/ethiopia/wave_5/2021_merge.do"

		do			"$code/malawi/wave_1/2010_iv_vars.do"
		do			"$code/malawi/wave_1/2010_merge.do"
		do			"$code/malawi/wave_2/2013_iv_vars.do"
		do			"$code/malawi/wave_2/2013_merge.do"
		do			"$code/malawi/wave_3/2016_iv_vars.do"
		do			"$code/malawi/wave_3/2016_merge.do"
		do			"$code/malawi/wave_4/2019_iv_vars.do"
		do			"$code/malawi/wave_4/2019_merge.do"

		do			"$code/nigeria/wave_1/2010_secta5a_h_w1.do"
		do			"$code/nigeria/wave_1/2010_ivs.do"
		do			"$code/nigeria/wave_1/2010_merge.do"
		do			"$code/nigeria/wave_2/2012_secta5a_h_w1.do"
		do			"$code/nigeria/wave_2/2012_ivs.do"
		do			"$code/nigeria/wave_2/2012_merge.do"
		do			"$code/nigeria/wave_3/2015_secta5a_h_w3.do"
		do			"$code/nigeria/wave_3/2015_ivs.do"
		do			"$code/nigeria/wave_3/2015_merge.do"
		do			"$code/nigeria/wave_4/2018_secta5a_h_w4.do"
		do			"$code/nigeria/wave_4/2018_ivs.do"
		do			"$code/nigeria/wave_4/2018_merge.do"



	}

* assemble the thesis panels from preserved wave inputs
	if inlist("`stage'", "all", "prepare", "eth") {
		do			"$code/ethiopia/eth_append.do"
	}
	if inlist("`stage'", "all", "prepare", "mwi") {
		do			"$code/malawi/mwi_append.do"
	}
	if inlist("`stage'", "all", "prepare", "nga") {
		do			"$code/nigeria/nga_append.do"
	}
************************************************************************
**# 3 - run analysis .do files
************************************************************************

* restore each country's thesis specification grid and inference
	if inlist("`stage'", "all", "mwi") {
		do			"$code/replication/all_models_mwi.do"
	}
	if inlist("`stage'", "all", "eth") {
		do			"$code/replication/all_models_eth.do"
	}
	if inlist("`stage'", "all", "nga") {
		do			"$code/replication/all_models_nga.do"
	}

************************************************************************
**# 4 - verify country panels and close log
************************************************************************

* check the saved outputs rather than relying on successful script returns
	global			logout "$data/lsms_risk_ag_data/regression_data/logs"
	cap log close
	log using		"$logout/projectdo_`stage'", append
	foreach country in ethiopia malawi nigeria {
		if "`country'" == "ethiopia" local cc eth
		if "`country'" == "malawi" local cc mwi
		if "`country'" == "nigeria" local cc nga
		use			"$data/lsms_risk_ag_data/regression_data/`country'/`cc'_complete", ///
				clear
		isid		hh_id_obs wave
		assert		_N > 0
		display		"verified panel: `cc'_complete"
		count
		tabulate	wave
	}

* verify full replication outputs against the preserved numerical references
	if inlist("`stage'", "all", "validate", "mwi", "eth", "nga") {
		foreach cc in eth mwi nga {
			if inlist("`stage'", "eth", "mwi", "nga") & "`cc'" != "`stage'" continue
			use			"$data/lsms_risk_ag_data/results/`cc'_results${result_suffix}", clear
			isid			country sat rain shock model, missok
			if $bootstrap_reps > 0 assert requested_reps == $bootstrap_reps
			assert			inrange(successful_reps, 2, requested_reps) if requested_reps > 0
			assert			failed_reps == requested_reps - successful_reps if requested_reps > 0
			list			sat rain shock model requested_reps successful_reps failed_reps ///
					if failed_reps > 0 & !missing(failed_reps), noobs
			if "`cc'" == "nga" & $bootstrap_reps == 1000 {
			* reproduce the complete-draw counts in the April 23 thesis log
				generate		expected_reps = 1000
				replace		expected_reps = 995 if sat == "rf2" & rain == "v01" ///
						& shock == "v07" & model == "mod2"
				replace		expected_reps = 983 if sat == "rf2" & rain == "v01" ///
						& shock == "v07" & model == "mod3"
				replace		expected_reps = 984 if sat == "rf2" & rain == "v01" ///
						& shock == "v09" & model == "mod3"
				replace		expected_reps = 853 if sat == "rf2" & rain == "v01" ///
						& shock == "v14" & model == "mod2"
				replace		expected_reps = 212 if sat == "rf2" & rain == "v01" ///
						& shock == "v14" & model == "mod3"
				replace		expected_reps = 998 if sat == "rf2" & rain == "v05" ///
						& shock == "v14" & model == "mod3"
				assert			successful_reps == expected_reps
			}
			assert			!missing(beta_ap, beta_ds, se_ap, se_ds)
			assert			se_ap > 0 & se_ds > 0
			if "`cc'" == "eth" assert _N == 54
			if "`cc'" != "eth" assert _N == 84
			if "`cc'" == "mwi" {
			* check the published product/model ranges on their reported four-decimal scale
				preserve
				collapse (min) lo_ap=beta_ap lo_ds=beta_ds ///
						(max) hi_ap=beta_ap hi_ds=beta_ds, by(sat model)
				frame create thesis_ranges str3 sat str4 model ///
						double expected_lo_ap double expected_hi_ap ///
						double expected_lo_ds double expected_hi_ds
				frame post thesis_ranges ///
						("rf1") ("mod1") (.0075) (.0077) (-.0001) (-.0001)
				frame post thesis_ranges ///
						("rf1") ("mod2") (.0076) (.0078) (-.0001) (-.0001)
				frame post thesis_ranges ///
						("rf1") ("mod3") (.0076) (.0078) (-.0001) (-.0001)
				frame post thesis_ranges ///
						("rf2") ("mod1") (.2926) (.2947) (-.0044) (-.0044)
				frame post thesis_ranges ///
						("rf2") ("mod2") (.2689) (.2902) (-.0043) (-.0039)
				frame post thesis_ranges ///
						("rf2") ("mod3") (.2793) (.3039) (-.0045) (-.0042)
				frame post thesis_ranges ///
						("rf3") ("mod1") (-.0863) (-.0591) (.0007) (.0009)
				frame post thesis_ranges ///
						("rf3") ("mod2") (-.0873) (-.0588) (.0007) (.0009)
				frame post thesis_ranges ///
						("rf3") ("mod3") (-.0885) (-.0589) (.0007) (.0010)
				frame post thesis_ranges ///
						("rf4") ("mod1") (.2104) (.2577) (.0018) (.0024)
				frame post thesis_ranges ///
						("rf4") ("mod2") (.1974) (.2572) (.0020) (.0026)
				frame post thesis_ranges ///
						("rf4") ("mod3") (.1486) (.2485) (.0017) (.0025)
				frame post thesis_ranges ///
						("rf5") ("mod1") (.0242) (.0244) (-.0017) (-.0017)
				frame post thesis_ranges ///
						("rf5") ("mod2") (.0242) (.0245) (-.0017) (-.0017)
				frame post thesis_ranges ///
						("rf5") ("mod3") (.0243) (.0248) (-.0017) (-.0017)
				frame post thesis_ranges ///
						("rf6") ("mod1") (-.7027) (-.6928) (.0042) (.0042)
				frame post thesis_ranges ///
						("rf6") ("mod2") (-.7099) (-.6389) (.0035) (.0043)
				frame post thesis_ranges ///
						("rf6") ("mod3") (-.7153) (-.5740) (.0027) (.0046)
				frame thesis_ranges: isid sat model
				frlink			1:1 sat model, frame(thesis_ranges)
				assert			!missing(thesis_ranges)
				frget			expected_*, from(thesis_ranges)
				foreach endpoint in lo_ap hi_ap lo_ds hi_ds {
					assert			abs(`endpoint' - expected_`endpoint') <= .000051
				}
				list			sat model lo_ap hi_ap lo_ds hi_ds, sepby(sat) noobs
				frame drop thesis_ranges
				restore


			}
			if inlist("`cc'", "eth", "nga") {
				rename			(beta_ap beta_ds se_ap se_ds) (run_ap run_ds run_se_ap run_se_ds)
				merge			1:1 country sat rain shock model using ///
						"$data/lsms_risk_ag_data/results/`cc'_results", assert(match) nogen
				generate		double difference_ap = abs(run_ap - beta_ap)
				generate		double difference_ds = abs(run_ds - beta_ds)
				generate		double difference_se_ap = abs(run_se_ap - se_ap)
				generate		double difference_se_ds = abs(run_se_ds - se_ds)
				tabstat		difference_*, statistics(n max)
				assert			difference_ap < 0.000001 & difference_ds < 0.000001
				if $bootstrap_reps == 1000 {
					assert			difference_se_ap < 0.000001 & difference_se_ds < 0.000001
				}
			}
			foreach measure in ap ds {
				confirm file "$data/lsms_risk_ag_data/results/figures/`cc'_`measure'_coef${result_suffix}.png"
				confirm file "$data/lsms_risk_ag_data/results/figures/`cc'_`measure'_coef${result_suffix}.eps"
			}
			display		"verified thesis output: `cc', $bootstrap_reps requested replications"
		}
	}
* close the audit log
	log close

/* END */

