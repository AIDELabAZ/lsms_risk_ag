* Project: lsms risk ag
* Created on: feb 2025
* Created by: reece
* Edited on: 2 dec 2026
* Edited by: codex
* Stata v.18

* does
	* loads multi country data set
	* outputs results file for analysis
	* compares the accepted thesis estimator with the task 4 candidate

* assumes
	* cleaned, merged (weather), and appended (waves) data

* TO DO:
	*

	
********************************************************************************
**# 0 - task 4 estimator
********************************************************************************

* load the same estimator for the three country specification grids
	args			stage
	cap program drop risk_task4
	cap program drop risk_task4_moments
	cap program drop risk_task4_preference
	cap program drop risk_task4_audit
	cap program drop risk_task4_audit_draw
	cap program drop risk_task4_grid
	cap program drop risk_task4_bootstrap

**## 0.1 - conditional moments and derivatives

program define risk_task4_moments, rclass sortpreserve
	args			panel rain lag instruments basis mean_sample check

	* keep the five terms endogenous in every conditional moment equation
	local			inputs std_f std_f2 std_s std_s2 std_fs
	local			precision double
	if "`basis'" == "legacy" local precision float
	tempvar			e1 e2 e3 fitted group_size
	tempname		moments b omitted
	matrix			`moments' = J(5, 3, .)
	local			n_mean .
	local			groups .
	local			singletons .
	local			negative_variance .
	local			j 0

	foreach outcome in std_y `e2' `e3' {
		local			++j
		capture xtivreg		`outcome' hh_size `rain' `rain'_sq i.year ///
					(`inputs' = `instruments' `lag'), fe vce(cluster `panel')
		local			rc = _rc
		if `rc' {
			noisily display as error "`rain' `basis' moment `j' failed: r(`rc')"
			exit `rc'
		}
		matrix			`b' = e(b)
		_ms_omit_info		`b'
		matrix			`omitted' = r(omit)

		* take coefficients from the current moment equation before refitting
		local			i 0
		foreach x of local inputs {
			local			++i
			local			column = colnumb(`b', "`x'")
			if missing(`column') | el(`omitted', 1, `column') == 1 {
				noisily display as error "`rain' `basis' moment `j': `x' omitted"
				exit 481
			}
			matrix			`moments'[`i', `j'] = _b[`x']
			if "`basis'" == "legacy" & "`check'" != "" {
				assert			_b[`x'] == el(`b', 1, `i')
			}
		}
		assert			!missing(_b[std_f], _b[std_f2], _b[std_s], ///
					_b[std_s2], _b[std_fs])
		if `j' == 1 {
			* fit higher central moments only on the IV-FE mean support
			generate byte		`mean_sample' = e(sample)
			local			n_mean = e(N)
			local			groups = e(N_g)
			predict `precision'	`e1' if `mean_sample', e
			generate `precision'	`e2' = `e1'^2
			generate `precision'	`e3' = `e1'^3
			if "`check'" != "" {
				assert			`mean_sample' == !missing(`e1', `e2', `e3')
				predict double		`fitted' if `mean_sample', xbu
				assert			reldif(std_y - `fitted', `e1') < 1e-6 ///
							if `mean_sample'
				bysort `panel': egen	`group_size' = total(`mean_sample')
				count if		`mean_sample' & `group_size' == 1
				local			singletons = r(N)
				drop			`fitted'
			}
		}
		else {
			assert			`mean_sample' == e(sample)
			if `j' == 2 & "`check'" != "" & "`basis'" != "legacy" {
				predict double		`fitted' if `mean_sample', xbu
				count if		`mean_sample' & `fitted' < 0
				local			negative_variance = r(N)
			}
		}

		* evaluate quadratic derivatives at observed input quantities
		generate `precision'	`basis'_mu`j'_f = _b[std_f] ///
					+ 2 * _b[std_f2] * std_f + _b[std_fs] * std_s
		generate `precision'	`basis'_mu`j'_s = _b[std_s] ///
					+ 2 * _b[std_s2] * std_s + _b[std_fs] * std_f
		if "`check'" != "" & "`basis'" != "legacy" {
			local			h .0001
			foreach input in f s {
				local			other = cond("`input'" == "f", "s", "f")
				assert			reldif(`basis'_mu`j'_`input', ///
							(_b[std_`input'] * (std_`input' + `h') ///
							+ _b[std_`input'2] * (std_`input' + `h')^2 ///
							+ _b[std_fs] * (std_`input' + `h') * std_`other' ///
							- _b[std_`input'] * (std_`input' - `h') ///
							- _b[std_`input'2] * (std_`input' - `h')^2 ///
							- _b[std_fs] * (std_`input' - `h') * std_`other') ///
							/ (2 * `h')) < 1e-6 if `mean_sample' in 1/100
			}
		}
	}
	matrix rownames		`moments' = `inputs'
	matrix colnames		`moments' = mean variance third
	return matrix		moments = `moments'
	return scalar		n_mean = `n_mean'
	return scalar		households = `groups'
	return scalar		singletons = `singletons'
	return scalar		negative_variance = `negative_variance'
end

**## 0.2 - numerically stable constrained sure

	capture mata: mata drop risk_task4_sure()
	mata:
	void risk_task4_sure(string scalar yvars, string scalar seedvars, string scalar fertvars,
			string scalar sample, string scalar results)
	{
		real matrix y, xs, xf, stacked, residuals, sigma, w, ws, wf
		real colvector coefficients
		real rowvector norms, variances
		real scalar n, rank, k, residual_ratio

		y = st_data(., tokens(yvars), sample)
		n = rows(y)
		xs = (st_data(., tokens(seedvars), sample), J(n, 1, 1), J(n, 1, 0))
		xf = (st_data(., tokens(fertvars), sample), J(n, 1, 0), J(n, 1, 1))
		k = cols(xs)
		st_matrix(results, J(1, k + 2, .))
		st_local("rc", "481")
		if (n <= k) return

		// shared columns impose the restrictions before either least-squares solve.
		norms = sqrt(colsum(xs:^2 + xf:^2))
		if (min(norms) == 0) return
		xs = xs :/ norms
		xf = xf :/ norms
		stacked = (xs \ xf)
		coefficients = qrsolve(stacked, vec(y), rank)
		if (rank != k) return

		// as in reg3, use restricted first-pass residuals to weight the second pass.
		residuals = y - (xs * coefficients, xf * coefficients)
		sigma = quadcross(residuals, residuals) / n
		variances = diagonal(sigma)'
		st_local("rc", "506")
		if (min(variances) <= 0 | hasmissing(variances)) return
		// reject an effectively singular residual correlation matrix
		residual_ratio = 1 - (sigma[1,2] / sqrt(variances[1] * variances[2]))^2
		if (residual_ratio <= 1e-12 | hasmissing(residual_ratio)) return
		w = lusolve(cholesky(sigma), I(2))
		if (hasmissing(w)) return
		ws = w[1,1] * xs + w[1,2] * xf
		wf = w[2,1] * xs + w[2,2] * xf
		stacked = (ws \ wf)
		coefficients = qrsolve(stacked, vec(y * w'), rank)
		st_local("rc", "481")
		if (rank != k | hasmissing(coefficients)) return
		st_matrix(results, (n, residual_ratio, (coefficients' :/ norms)))
		st_local("rc", "0")
	}
	end

**## 0.3 - constrained preference system

program define risk_task4_preference, rclass
	args			basis method sample shock1 shock2 shock3 audit

	* keep the margin intercepts separate and constrain the preference and shock slopes
	local			seed `basis'_mu2_s `basis'_mu3_s
	local			fert `basis'_mu2_f `basis'_mu3_f
	local			n_constraints 2
	local			precision double
	if "`basis'" == "legacy" local precision float
	constraint free
	local			c2 = r(free)
	constraint define	`c2' [seed]`basis'_mu2_s = [fert]`basis'_mu2_f
	constraint free
	local			c3 = r(free)
	constraint define	`c3' [seed]`basis'_mu3_s = [fert]`basis'_mu3_f
	local			restrictions `c2' `c3'
	forvalues k = 1/3 {
		local			w `shock`k''
		if "`w'" == "" continue
		tempvar			s2_`k' s3_`k' f2_`k' f3_`k'
		foreach margin in s f {
			foreach j in 2 3 {
				generate `precision'	``margin'`j'_`k'' = `w' * `basis'_mu`j'_`margin'
			}
		}
		local			seed `seed' `w' `s2_`k'' `s3_`k''
		local			fert `fert' `w' `f2_`k'' `f3_`k''
		foreach j in 2 3 {
			constraint free
			local			c = r(free)
			constraint define	`c' [seed]`s`j'_`k'' = [fert]`f`j'_`k''
			local			restrictions `restrictions' `c'
		}
		constraint free
		local			c = r(free)
		constraint define	`c' [seed]`w' = [fert]`w'
		local			restrictions `restrictions' `c'
		local			n_constraints = `n_constraints' + 3
	}

	* impose the same restrictions through a shared basis for the candidate fit
	if "`method'" == "direct" {
		constraint drop		`restrictions'
		tempvar			eligible
		tempname		b
		generate byte		`eligible' = `sample'
		markout			`eligible' `basis'_mu1_s `basis'_mu1_f `seed' `fert'
		mata:			risk_task4_sure("`basis'_mu1_s `basis'_mu1_f", "`seed'", ///
						"`fert'", "`eligible'", "`b'")
		if `rc' exit `rc'
		return scalar		n = `b'[1,1]
		return scalar		covariance_ratio = `b'[1,2]
		return scalar		theta2 = `b'[1,3]
		return scalar		theta3 = `b'[1,4]
		local			col 4
		forvalues k = 1/3 {
			if "`shock`k''" == "" continue
			local			++col
			return scalar		shock_lag`k' = `b'[1,`col']
			local			++col
			return scalar		theta2_lag`k' = `b'[1,`col']
			local			++col
			return scalar		theta3_lag`k' = `b'[1,`col']
		}
		exit
	}

	* audit the historical default and the explicit sure on the same generated regressors
	capture reg3	(seed: `basis'_mu1_s `seed') ///
				(fert: `basis'_mu1_f `fert') if `sample', ///
				constraint(`restrictions') nolog `method'
	local			rc = _rc
	constraint drop		`restrictions'
	if `rc' != 0 exit `rc'
	local			omitted = e(k_autoCns)
	local			columns_lost = 2 + 2 * `n_constraints' - e(k)
	if "`audit'" != "" {
		return scalar		omitted = `omitted'
		return scalar		columns_lost = `columns_lost'
		exit
	}
	if `omitted' != 0 | `columns_lost' != 0 exit 481

	* extract both margins by name and verify the imposed equalities
	local			k : word count `seed'
	forvalues i = 1/`k' {
		local			s : word `i' of `seed'
		local			f : word `i' of `fert'
		assert			reldif(_b[seed:`s'], _b[fert:`f']) < 1e-8
	}
	return scalar		n = e(N)
	return scalar		theta2 = _b[seed:`basis'_mu2_s]
	return scalar		theta3 = _b[seed:`basis'_mu3_s]
	forvalues k = 1/3 {
		if "`shock`k''" == "" continue
		return scalar		theta2_lag`k' = _b[seed:`s2_`k'']
		return scalar		theta3_lag`k' = _b[seed:`s3_`k'']
		return scalar		shock_lag`k' = _b[seed:`shock`k'']
	}
end

**## 0.4 - historical row bootstrap failure audit

program define risk_task4_audit_draw, rclass
	args			sample s1 s2 s3

	* replay the historical preference fit and try the same sur with direct restrictions
	capture noisily risk_task4_preference legacy "" `sample' "`s1'" "`s2'" "`s3'" audit
	local			historical_rc = _rc
	local			omitted = cond(`historical_rc' == 0, r(omitted), .)
	local			columns_lost = cond(`historical_rc' == 0, r(columns_lost), .)
	local			direct_rc -1
	if `historical_rc' != 0 | `omitted' != 0 | `columns_lost' != 0 {
		capture risk_task4_preference legacy direct `sample' "`s1'" "`s2'" "`s3'"
		local			direct_rc = _rc
	}
	return scalar		historical_rc = `historical_rc'
	return scalar		omitted = `omitted'
	return scalar		columns_lost = `columns_lost'
	return scalar		direct_rc = `direct_rc'
end

program define risk_task4_audit
	args			sample s1 s2 s3

	* use the observed preference support, as the historical bootstrap prefix did
	preserve
	quietly risk_task4_preference legacy "" `sample' "`s1'" "`s2'" "`s3'"
	keep if			e(sample)
	tempfile		source draw_status
	tempname		status
	quietly save		"`source'"
	postfile		`status' int historical_rc omitted columns_lost direct_rc using "`draw_status'"
	set seed		2045
	forvalues draw = 1/$bootstrap_reps {
		quietly use		"`source'", clear
		quietly bsample
		quietly risk_task4_audit_draw `sample' "`s1'" "`s2'" "`s3'"
		post			`status' (r(historical_rc)) (r(omitted)) (r(columns_lost)) (r(direct_rc))
	}
	postclose		`status'
	use			"`draw_status'", clear
	assert			_N == $bootstrap_reps
	tabulate		historical_rc direct_rc, missing
	tabulate		omitted columns_lost, missing
	restore
end

**## 0.5 - matched specification identifiers

program define risk_task4_grid, rclass
	args			sat shocks1 shocks2 shocks3

	local			grid 1
	foreach s1 of local shocks1 {
		if substr("`s1'", 5, 3) != "`sat'" continue
		local			stub = substr("`s1'", 1, 9)
		assert			strpos(" `shocks2' ", " `stub'2 ") > 0 ///
					& strpos(" `shocks3' ", " `stub'3 ") > 0
		local			shock = substr("`s1'", 1, 3)
		local			grid `grid' 2`shock' 3`shock'
	}
	return local		grid `grid'
end

**## 0.6 - full-procedure cluster bootstrap

program define risk_task4_bootstrap
	args			country rains shocks1 shocks2 shocks3 instruments points

	* preserve the accepted standardization and use the same country draws for every fit
	local			cluster hh_id_obs
	if "$task4_cluster" == "ea" local cluster ea_id_obs
	assert			!missing(`cluster')
	if "$task4_cluster" == "ea" {
		bysort hh_id_obs (`cluster'): assert `cluster'[1] == `cluster'[_N]
	}
	tempvar			draw_cluster draw_hh cluster_tag
	quietly egen byte	`cluster_tag' = tag(`cluster')
	quietly count if	`cluster_tag'
	local			n_clusters = r(N)
	drop			`cluster_tag'
	display as text		"`country' bootstrap: `n_clusters' $task4_cluster clusters, " _N " rows"
	tempfile		draws
	tempname		estimates
	postfile		`estimates' str3 sat str3 rain str3 shock str4 model ///
					double ap_std ds_std paired_ap_std paired_ds_std ///
					int legacy_moments_rc candidate_moments_rc legacy_rc candidate_rc ///
					using "`draws'", replace

	sort			hh_id_obs wave
	set seed		2045
	forvalues draw = 1/$bootstrap_reps {
		preserve
		quietly bsample, cluster(`cluster') idcluster(`draw_cluster')
		quietly egen long	`draw_hh' = group(`draw_cluster' hh_id_obs)
		isid			`draw_hh' wave
		quietly xtset		`draw_hh'
		display as text		"`country' $task4_cluster draw `draw' of $bootstrap_reps"
		foreach v of local rains {
			local			sat = substr("`v'", 5, 3)
			local			rain = substr("`v'", 1, 3)
			tempvar			legacy_sample mean_sample
			capture quietly risk_task4_moments `draw_hh' `v' `v'_t1 ///
						"`instruments'" legacy `legacy_sample'
			local			legacy_moments_rc = _rc
			capture quietly risk_task4_moments `draw_hh' `v' `v'_t1 ///
						"`instruments'" corrected `mean_sample'
			local			candidate_moments_rc = _rc
			if `legacy_moments_rc' == 0 & `candidate_moments_rc' == 0 {
				assert			`legacy_sample' == `mean_sample'
			}

			quietly risk_task4_grid `sat' "`shocks1'" "`shocks2'" "`shocks3'"
			foreach spec in `r(grid)' {
				local			model = substr("`spec'", 1, 1)
				local			shock = substr("`spec'", 2, 3)
				local			s1
				local			s2
				local			s3
				if `model' > 1 local s1 `shock'_`sat'_t1
				if `model' == 3 {
					local			s2 `shock'_`sat'_t2
					local			s3 `shock'_`sat'_t3
				}

				* reestimate both methods on the same eligible observations in this draw
				local			legacy_rc .
				local			candidate_rc .
				local			old_ap .
				local			old_ds .
				local			old_n .
				local			ap .
				local			ds .
				if `legacy_moments_rc' == 0 {
					capture quietly risk_task4_preference legacy "" `legacy_sample' "`s1'" "`s2'" "`s3'"
					local			legacy_rc = _rc
					if `legacy_rc' == 0 {
						local			old_ap = 2 * r(theta2)
						local			old_ds = -6 * r(theta3)
						local			old_n = r(n)
					}
				}
				if `candidate_moments_rc' == 0 {
					capture quietly risk_task4_preference corrected direct `mean_sample' "`s1'" "`s2'" "`s3'"
					local			candidate_rc = _rc
					if `candidate_rc' == 0 {
						if `old_n' < . assert `old_n' == r(n)
						local			ap = 2 * r(theta2)
						local			ds = -6 * r(theta3)
					}
				}
				if `legacy_moments_rc' | `candidate_moments_rc' | `legacy_rc' | `candidate_rc' {
					display as text		"`v' mod`model' `shock' return codes (legacy/candidate): " ///
								"moments `legacy_moments_rc'/`candidate_moments_rc', " ///
								"preference `legacy_rc'/`candidate_rc'"
				}
				post			`estimates' ("`sat'") ("`rain'") ("`shock'") ("mod`model'") ///
							(`ap') (`ds') (`ap' - `old_ap') (`ds' - `old_ds') ///
							(`legacy_moments_rc') (`candidate_moments_rc') ///
							(`legacy_rc') (`candidate_rc')
			}
			capture drop		legacy_mu*
			capture drop		corrected_mu*
			capture drop		`legacy_sample'
			capture drop		`mean_sample'
		}
		restore
	}
	postclose		`estimates'

	* summarize requested draws, including rejected systems, with the fixed outcome scale
	use			"`draws'", clear
	local			key sat rain shock model
	bysort `key': assert	_N == $bootstrap_reps
	assert			missing(ap_std) == missing(ds_std)
	assert			missing(paired_ap_std) == missing(paired_ds_std)
	local			intervals
	foreach estimate in ap_std ds_std paired_ap_std paired_ds_std {
		by `key': egen double	lo_`estimate' = pctile(`estimate'), p(2.5)
		by `key': egen double	hi_`estimate' = pctile(`estimate'), p(97.5)
		local			intervals `intervals' lo_`estimate' hi_`estimate'
	}
	generate byte		failed_moments = candidate_moments_rc != 0
	generate byte		failed_preferences = candidate_rc != 0 & !failed_moments
	collapse		(count) successful_reps=ap_std paired_reps=paired_ap_std ///
					(sum) failed_moments failed_preferences ///
					(sd) se_ap_std=ap_std se_ds_std=ds_std ///
					se_paired_ap_std=paired_ap_std se_paired_ds_std=paired_ds_std ///
					(firstnm) `intervals', by(`key')
	generate long		requested_reps = $bootstrap_reps
	assert			inrange(paired_reps, 0, successful_reps)
	assert			successful_reps + failed_moments + failed_preferences == requested_reps
	generate str3		country = "`country'"
	merge			1:1 country `key' using "`points'", ///
					assert(match) nogen keepusing(sd_revenue aligned_theta2 aligned_theta3 ap_std ds_std)
	generate double		paired_ap_std = ap_std - 2 * aligned_theta2
	generate double		paired_ds_std = ds_std + 6 * aligned_theta3
	drop			aligned_theta2 aligned_theta3
	foreach statistic in se lo hi {
		foreach measure in ap ds {
			local			power = cond("`measure'" == "ap", 1, 2)
			replace			`statistic'_`measure'_std = . if successful_reps < 2
			replace			`statistic'_paired_`measure'_std = . if paired_reps < 2
			generate double		`statistic'_`measure'_revenue = ///
							`statistic'_`measure'_std / sd_revenue^`power'
		}
	}
	generate str9		resample_unit = "$task4_cluster"
	generate long		resample_clusters = `n_clusters'
	isid			country `key', missok
	tabstat			requested_reps successful_reps paired_reps failed_moments failed_preferences, ///
					statistics(n min max sum)
	list			`key' successful_reps paired_reps failed_moments failed_preferences ///
					if successful_reps != requested_reps | paired_reps != requested_reps, noobs
	compress
	save			"$task4_output/`country'_results_analysis_${task4_cluster}_$bootstrap_reps.dta", replace
end

**## 0.7 - sequential point estimates and benchmark comparison

program define risk_task4
	args			country rains lags shocks1 shocks2 shocks3 instruments outcome_sd stage

	* the thesis panel and its original outcome scale define the comparison
	assert			`outcome_sd' > 0 & `outcome_sd' < .
	isid			hh_id_obs wave
	local			rain_squares
	foreach v of local rains {
		local			rain_squares `rain_squares' `v'_sq
	}
	keep			hh_id_obs wave year ea_id_obs hh_size std_y std_f std_f2 std_s std_s2 std_fs ///
					`instruments' `rains' `rain_squares' `lags' `shocks1' `shocks2' `shocks3'
	tempfile		points
	tempname		results legacy_moments corrected_moments
	postfile		`results' str3 country str3 sat str3 rain str3 shock str4 model ///
					double legacy_theta2 legacy_theta3 sur_theta2 sur_theta3 ///
					double direct_legacy_theta2 direct_legacy_theta3 ///
					double precise_theta2 precise_theta3 theta2 theta3 covariance_ratio ///
					double kp_p swf_f swf_f2 swf_s swf_s2 swf_fs ///
					double aligned_theta2 aligned_theta3 ///
					double theta2_lag1 theta3_lag1 shock_lag1 ///
					double theta2_lag2 theta3_lag2 shock_lag2 ///
					double theta2_lag3 theta3_lag3 shock_lag3 ///
					long n_legacy n_mean n_preference households singletons negative_variance ///
					int rc_sur rc_sure_double rc_direct_legacy rc_precise rc_candidate rc_aligned ///
					using "`points'", replace

	if "`stage'" == "analysis_audit" & $bootstrap_reps < 2 exit 198
	tempvar			pooled_support first_support
	generate byte		`pooled_support' = 0
	local			common_support 1
	foreach v of local rains {
		if "`stage'" == "analysis_audit" & !inlist("`v'", "v01_rf2", "v05_rf2") continue
		local			sat = substr("`v'", 5, 3)
		local			rain = substr("`v'", 1, 3)
		local			t `v'_t1
		assert			strpos(" `lags' ", " `t' ") > 0
		display as text		"`country' `sat' `rain'"

		* compare named legacy extraction and double-precision moments on identical IV support
		tempvar			legacy_sample mean_sample all_obs
		quietly risk_task4_moments hh_id_obs `v' `t' "`instruments'" legacy `legacy_sample' check
		matrix			`legacy_moments' = r(moments)
		quietly risk_task4_moments hh_id_obs `v' `t' "`instruments'" corrected `mean_sample' check
		matrix			`corrected_moments' = r(moments)
		local			n_mean = r(n_mean)
		local			households = r(households)
		local			singletons = r(singletons)
		local			negative_variance = r(negative_variance)
		assert			`legacy_sample' == `mean_sample'
		quietly replace		`pooled_support' = 1 if `mean_sample'
		capture confirm variable	`first_support'
		if _rc {
			generate byte		`first_support' = `mean_sample'
		}
		else {
			capture assert		`first_support' == `mean_sample'
			if _rc local common_support 0
		}
		tempname		legacy_mean corrected_mean
		matrix			`legacy_mean' = `legacy_moments'[1...,1]
		matrix			`corrected_mean' = `corrected_moments'[1...,1]
		assert			mreldif(`legacy_mean', `corrected_mean') < 1e-12
		matrix list		`legacy_moments', title("historical precision")
		matrix list		`corrected_moments', title("double precision")
		generate byte		`all_obs' = 1
		display as text		"mean sample: `n_mean' observations, `households' households, " ///
					"`singletons' singleton observations, `negative_variance' negative fitted variances"
		* the same support and instruments give one first-stage system for all three moments
		if "`stage'" != "analysis_audit" {
			fvrevar			i.year
			local			year_indicators `r(varlist)'
			quietly xtivreg2	std_y hh_size `v' `v'_sq `year_indicators' ///
						(std_f std_f2 std_s std_s2 std_fs = `instruments' `t') ///
						if `mean_sample', fe cluster(hh_id_obs) first
			assert			e(N) == `n_mean' - `singletons'
			local			kp_p = e(idp)
			display as text		"collinear terms in first-stage check: `e(collin)'"
			tempname		first
			matrix			`first' = e(first)
			local			strength (`kp_p')
			foreach term in f f2 s s2 fs {
				assert			!missing(`first'["SWF","std_`term'"])
				local			strength `strength' (`first'["SWF","std_`term'"])
			}
			matrix list		`first', title("conditional first-stage diagnostics (SWF row)")
			drop			`year_indicators'
		}

		quietly risk_task4_grid	`sat' "`shocks1'" "`shocks2'" "`shocks3'"
		foreach spec in `r(grid)' {
			local			model = substr("`spec'", 1, 1)
			local			shock = substr("`spec'", 2, 3)
			local			s1
			local			s2
			local			s3
			if `model' > 1 local s1 `shock'_`sat'_t1
			if `model' == 3 {
				local			s2 `shock'_`sat'_t2
				local			s3 `shock'_`sat'_t3
			}
			display as text		"`country' `sat' `rain' mod`model' `shock'"

			if "`stage'" == "analysis_audit" {
				* the six incomplete systems in the accepted nigeria reference
				if ("`rain'" == "v01" & inlist("`shock'", "v07", "v14")) ///
						| ("`rain'" == "v01" & "`shock'" == "v09" & `model' == 3) ///
						| ("`rain'" == "v05" & "`shock'" == "v14" & `model' == 3) {
					risk_task4_audit	`all_obs' "`s1'" "`s2'" "`s3'"
				}
				continue
			}

			* named extraction on historical support, then change only SUR syntax
			quietly risk_task4_preference legacy "" `all_obs' "`s1'" "`s2'" "`s3'"
			local			legacy_theta2 = r(theta2)
			local			legacy_theta3 = r(theta3)
			local			n_legacy = r(n)
			capture noisily risk_task4_preference legacy sure `all_obs' "`s1'" "`s2'" "`s3'"
			local			rc_sur = _rc
			local			sur_theta2 = cond(`rc_sur' == 0, r(theta2), .)
			local			sur_theta3 = cond(`rc_sur' == 0, r(theta3), .)
			if `rc_sur' == 0 assert r(n) == `n_legacy'

			* diagnose the numerical behavior of the legacy restriction projection
			capture risk_task4_preference corrected sure `all_obs' "`s1'" "`s2'" "`s3'"
			local			rc_sure_double = _rc
			capture risk_task4_preference legacy direct `all_obs' "`s1'" "`s2'" "`s3'"
			local			rc_direct_legacy = _rc
			local			direct_legacy_theta2 = cond(`rc_direct_legacy' == 0, r(theta2), .)
			local			direct_legacy_theta3 = cond(`rc_direct_legacy' == 0, r(theta3), .)
			if `rc_direct_legacy' == 0 assert r(n) == `n_legacy'

			* change precision on the same support, then require the iv mean support
			capture risk_task4_preference corrected direct `all_obs' "`s1'" "`s2'" "`s3'"
			local			rc_precise = _rc
			local			precise_theta2 = cond(`rc_precise' == 0, r(theta2), .)
			local			precise_theta3 = cond(`rc_precise' == 0, r(theta3), .)
			if `rc_precise' == 0 assert r(n) == `n_legacy'
			capture risk_task4_preference corrected direct `mean_sample' "`s1'" "`s2'" "`s3'"
			local			rc_candidate = _rc
			local			theta2 = cond(`rc_candidate' == 0, r(theta2), .)
			local			theta3 = cond(`rc_candidate' == 0, r(theta3), .)
			local			n_preference = cond(`rc_candidate' == 0, r(n), .)
			local			covariance_ratio = cond(`rc_candidate' == 0, r(covariance_ratio), .)
			local			interactions
			forvalues k = 1/3 {
				foreach slope in theta2 theta3 shock {
					local			interaction = cond(`rc_candidate' == 0, r(`slope'_lag`k'), .)
					local			interactions `interactions' (`interaction')
				}
			}
			capture quietly risk_task4_preference legacy "" `mean_sample' "`s1'" "`s2'" "`s3'"
			local			rc_aligned = _rc
			local			aligned_theta2 = cond(`rc_aligned' == 0, r(theta2), .)
			local			aligned_theta3 = cond(`rc_aligned' == 0, r(theta3), .)
			if `rc_aligned' == 0 & `rc_candidate' == 0 assert r(n) == `n_preference'
			post			`results' ("`country'") ("`sat'") ("`rain'") ("`shock'") ("mod`model'") ///
						(`legacy_theta2') (`legacy_theta3') (`sur_theta2') (`sur_theta3') ///
						(`direct_legacy_theta2') (`direct_legacy_theta3') ///
						(`precise_theta2') (`precise_theta3') (`theta2') (`theta3') ///
						(`covariance_ratio') `strength' (`aligned_theta2') (`aligned_theta3') `interactions' ///
						(`n_legacy') (`n_mean') (`n_preference') (`households') (`singletons') ///
						(`negative_variance') (`rc_sur') (`rc_sure_double') (`rc_direct_legacy') ///
						(`rc_precise') (`rc_candidate') (`rc_aligned')
		}
		drop			legacy_mu* corrected_mu* `legacy_sample' `mean_sample' `all_obs'
	}
	postclose		`results'
	if "`stage'" == "analysis_audit" exit

	* match each specification to the accepted run and keep both outcome scales explicit
	preserve
	use			"`points'", clear
	isid			country sat rain shock model, missok
	merge			1:1 country sat rain shock model using ///
					"$task4_reference/`country'_results_replication.dta", ///
					assert(match) nogen keepusing(beta_ap beta_ds se_ap se_ds successful_reps failed_reps)
	rename			(beta_ap beta_ds se_ap se_ds successful_reps failed_reps) ///
					(ref_theta2 ref_theta3 ref_se_theta2 ref_se_theta3 ref_successful ref_failed)
	foreach k in 2 3 {
		assert			reldif(legacy_theta`k', ref_theta`k') < 1e-6
		generate double		diff_sur_theta`k' = sur_theta`k' - legacy_theta`k'
		generate double		diff_solver_theta`k' = direct_legacy_theta`k' - sur_theta`k'
		generate double		diff_precision_theta`k' = precise_theta`k' - direct_legacy_theta`k'
		generate double		diff_sample_theta`k' = theta`k' - precise_theta`k'
	}
	generate double		sd_revenue = `outcome_sd'
	generate double		ap_std = 2 * theta2
	generate double		ds_std = -6 * theta3
	generate double		ap_revenue = ap_std / sd_revenue
	generate double		ds_revenue = ds_std / sd_revenue^2
	generate double		delta_ap_std = ap_std - 2 * ref_theta2
	generate double		delta_ds_std = ds_std + 6 * ref_theta3
	generate long		n_beyond_mean = n_legacy - n_preference
	assert			n_preference <= n_mean & n_preference <= n_legacy if rc_candidate == 0
	assert			!missing(ap_std, ds_std) if rc_candidate == 0
	tabstat			diff_* delta_* n_beyond_mean, statistics(n min max)
	tabulate		rc_candidate, missing
	keep			country sat rain shock model *theta* *lag* n_* households singletons ///
					negative_variance covariance_ratio kp_p swf_* rc_* diff_* ap_* ds_* delta_* ///
					sd_revenue ref_successful ref_failed
	compress
	save			"$task4_output/`country'_results_analysis_points.dta", replace
	quietly save		"`points'", replace
	restore
	if $bootstrap_reps > 0 {
		* the resampling frame contains the observations eligible in at least one mean fit
		display as text		"identical mean support across weather specifications: `common_support'"
		keep if			`pooled_support'
		drop			`pooled_support' `first_support'
		risk_task4_bootstrap	`country' "`rains'" "`shocks1'" "`shocks2'" "`shocks3'" ///
					"`instruments'" "`points'"
	}
end

* return to the country script and its audit log
	if "`stage'" == "task4" exit

********************************************************************************
**#0 - setup
********************************************************************************

* define paths

	global root 	"$data/lsms_risk_ag_data/regression_data/ethiopia"
	global export 	"$data/lsms_risk_ag_data/results"
	global logout 	"$data/lsms_risk_ag_data/regression_data/logs"

* open log 
	cap 	log 	close 
	log 	using 	"$logout/regressions", append

 	
********************************************************************************
**# 1 - load data
********************************************************************************
 
 	use 		"$root/eth_complete", clear
	
* ******************************************************************************
**# 2 - create variables we need for regression
* ******************************************************************************	

* drop missing plot area
	drop if 	plot_area_GPS == 0

* create log of yield, fert rate, seed rate, fert * seed
	egen 		std_y = std(harvest_kg2/plot_area_GPS)
	egen		std_f = std(nitrogen_kg2/plot_area_GPS)
	egen		std_s = std(isp)
	gen			std_f2 = std_f^2
	gen			std_s2 = std_s^2
	gen			std_fs = std_f*std_s
	
	
********************************************************************************
**# 3 - calculating ap and ds parameters
********************************************************************************

* set panel indicator
	xtset hh_id_obs
	
	
********************************************************************************
**## 3.1 - create loop for production regressions
********************************************************************************

* loop through rainfall in time t
	local			rain	v01_rf1 v05_rf1
	foreach v in `rain' {
		
	* loop through rainfall in time t-1
		local			lag	v01_rf1_t1 v05_rf1_t1
		foreach t in `lag' {
			
		* compare two rainfall variables and only use one from same source	
			if substr("`v'", 2, 2) == substr("`t'", 2, 2) {
				
			* production function with IV
				xtivreg 		std_y hh_size `v' i.year ///
									(std_f std_f2 std_s std_s2 std_fs = ///
									hh_electricity_access dist_popcenter ///
									extension dist_weekly `t'), ///
									fe vce(cluster hh_id_obs) 

****First Moment****************************************************************

			* generate fitted values (u1)			
				capture 		drop u1							
				predict 		u1, xb
	
			* store estimated coefficients from last reg into matrix 'a'
				capture 		matrix drop a
				matrix 			a = e(b)
	
			* extract the fertilizer coefficients from matrix 'a'
			* and store them as 'u1_f' and 'u1_f2'
				scalar 			u1_f = a[1,1]
				scalar 			u1_f2 = a[1,2]
	
			* extract the seed coefficients from matrix 'a'
			* and store them as 'u1_s' and 'u1_s2'
				scalar 			u1_s = a[1,3]
				scalar 			u1_s2 = a[1,4]
	
			* extract the interaction coefficients from matrix 'a'
			* and store it as 'u1_fs'
				scalar 			u1_fs = a[1,5]
	
			* computing marginal effect of seed and fertilizer
				capture 		drop mu1_s mu1_f
				gen 			mu1_s = u1_s + 2*u1_s2 * std_s + u1_fs * std_f
				gen 			mu1_f = u1_f + 2*u1_f2 * std_f + u1_fs * std_s
	
	
****Second Moment **************************************************************

			* generate residuals from the last regression
				capture 		drop resid1
				predict 		resid1, e 
	
			* generate squared residuals
				capture 		drop resid2
				gen 			resid2 = asinh(resid1^2)
	
			* regress on squared residuals
				xtreg 			resid2 std_f std_f2 std_s std_s2 std_fs /// 
									hh_size `v' i.year, fe ///
									vce(cluster hh_id_obs)
					
			* generate fitted values (u2)	
				capture 		drop u2 
				predict 		u2
	
			* store estimated coefficients from last reg into matrix 'a2'
				capture 		matrix drop a2
				matrix 			a2 = e(b)
	
			* extract the fertilizer coefficients from matrix 'a2'
			* (variance effect of fertilizer use)
				scalar 			u2_f = a2[1,1]
				scalar 			u2_f2 = a2[1,2]
	
			* extract the seed coefficients from matrix 'a2'
			* (variance effect of seed use)
				scalar 			u2_s = a2[1,3]
				scalar 			u2_s2 = a2[1,4]
	
			* extract the interaction coefficients from matrix 'a2'
			* (variance effect of the seed and fertilizer interaction)
				scalar 			u2_fs = a2[1,5]
	
			* computing variance effect of seed and fertilizer
				capture 		drop mu2_s mu2_f
				gen 			mu2_s = u2_s + 2*u2_s2 * std_s + u2_fs * std_f
				gen 			mu2_f = u2_f + 2*u2_f2 * std_f + u2_fs * std_s


****Third Moment ***************************************************************

			* generate cubed residuals
				capture 		drop resid3
				gen 			resid3 = asinh(resid1^3)
	
			* regress on cubed residuals
				xtreg 			resid3 std_f std_f2 std_s std_s2 std_fs /// 
									hh_size `v' i.year, fe ///
									vce(cluster hh_id_obs)

			* generate fitted values (u3)	
				capture 		drop u3
				predict 		u3
	
			* store estimated coefficients from last reg into matrix 'a3'
				capture 		matrix drop a3
				matrix 			a3 = e(b)
	
			* extract the fertilizer coefficients from matrix 'a2'
			* (skew effect of fertilizer use)
				scalar 			u3_f = a3[1,1]
				scalar 			u3_f2 = a3[1,2]
	
			* extract the seed coefficients from matrix 'a2'
			* (skew effect of seed use)
				scalar 			u3_s = a3[1,3]
				scalar 			u3_s2 = a3[1,4]
	
			* extract the interaction coefficients from matrix 'a2'
			* (skew effect of the seed and fertilizer interaction)
				scalar 			u3_fs = a3[1,5]
	
			* computing skew effect of seed and fertilizer
				capture 		drop mu3_s mu3_f
				gen 			mu3_s = u3_s + 2*u3_s2 * std_s + u3_fs * std_f
				gen 			mu3_f = u3_f + 2*u3_f2 * std_f + u3_fs * std_s

				
********************************************************************************
**## 3.2 - create loop for risk aversion regressions
********************************************************************************	
			
			* generate loop for shock variables
				local shock v07_rf1_t1 v09_rf1_t1 v11_rf1_t1 v13_rf1_t1 v14_rf1_t1
					foreach s in `shock' {
						
				* create interaction of moment and shock
					gen 			mod_mu2_s = `s' * mu2_s
					gen 			mod_mu3_s = `s' * mu3_s
					gen 			mod_mu2_f = `s' * mu2_f
					gen 			mod_mu3_f = `s' * mu3_f
				
 
				* constraint coefficients of the seed and fert moment to be equal
					constraint 		drop 1 2 3 4 5
					constraint 1 	[mu1_s]mu2_s = [mu1_f]mu2_f
					constraint 2 	[mu1_s]mu3_s = [mu1_f]mu3_f
					constraint 3 	[mu1_s]mod_mu2_s = [mu1_f]mod_mu2_f
					constraint 4 	[mu1_s]mod_mu3_s = [mu1_f]mod_mu3_f
					constraint 5 	[mu1_s]`s' = [mu1_f]`s'

				* Model 1: AP regression with no shock
					bootstrap, 		reps(100) seed(2045): ///
					reg3 			(mu1_s mu2_s mu3_s) ///
									(mu1_f mu2_f mu3_f), ///
									constraint(1 2) nolog

				* Model 2: AP regression with shock
					bootstrap, 		reps(100) seed(2045): ///
					reg3 			(mu1_s mu2_s mu3_s `s' mod_mu2_s mod_mu3_s) ///
									(mu1_f mu2_f mu3_f `s' mod_mu2_f mod_mu3_f), ///
									constraint(1 2 3 4 5) nolog

				* drop variables generated for AP regressions
					drop 			mod_mu2_s mod_mu3_s mod_mu2_f mod_mu3_f
			}	
			* drop variables generated in production regressions
				drop			mu1_s mu1_f mu2_s mu2_f mu3_s mu3_f ///
									u1 u2 u3 resid1 resid2 resid3	
		}
	}
}


* ******************************************************************************
**#4 - determine how long these shocks make people risk-averse
* ******************************************************************************
/*
	gen mod_mu2_seed2=mod_dr_anomaly_t_2*mu2_seed
	gen mod_mu3_seed2=mod_dr_anomaly_t_2*mu3_seed
	gen mod_mu2_fert2=mod_dr_anomaly_t_2*mu2_fert
	gen mod_mu3_fert2=mod_dr_anomaly_t_2*mu3_fert

	gen mod_mu2_seed3=mod_dr_anomaly_t_3*mu2_seed
	gen mod_mu3_seed3=mod_dr_anomaly_t_3*mu3_seed
	gen mod_mu2_fert3=mod_dr_anomaly_t_3*mu2_fert
	gen mod_mu3_fert3=mod_dr_anomaly_t_3*mu3_fert

	gen mod_mu2_seed4=mod_dr_anomaly_t_4*mu2_seed
	gen mod_mu3_seed4=mod_dr_anomaly_t_4*mu3_seed
	gen mod_mu2_fert4=mod_dr_anomaly_t_4*mu2_fert
	gen mod_mu3_fert4=mod_dr_anomaly_t_4*mu3_fert

	gen mod_mu2_seed5=mod_dr_anomaly_t_5*mu2_seed
	gen mod_mu3_seed5=mod_dr_anomaly_t_5*mu3_seed
	gen mod_mu2_fert5=mod_dr_anomaly_t_5*mu2_fert
	gen mod_mu3_fert5=mod_dr_anomaly_t_5*mu3_fert

	constraint drop 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17
	constraint 1 [mu1_seed]mu2_seed=[mu1_fert]mu2_fert
	constraint 2 [mu1_seed]mu3_seed=[mu1_fert]mu3_fert
	constraint 3 [mu1_seed]mod_mu2_seed=[mu1_fert]mod_mu2_fert
	constraint 4 [mu1_seed]mod_mu2_seed2=[mu1_fert]mod_mu2_fert2
	constraint 5 [mu1_seed]mod_mu2_seed3=[mu1_fert]mod_mu2_fert3
	constraint 6 [mu1_seed]mod_mu2_seed4=[mu1_fert]mod_mu2_fert4
	constraint 7 [mu1_seed]mod_mu2_seed5=[mu1_fert]mod_mu2_fert5
	constraint 8 [mu1_seed]mod_mu3_seed=[mu1_fert]mod_mu3_fert
	constraint 9 [mu1_seed]mod_mu3_seed2=[mu1_fert]mod_mu3_fert2
	constraint 10 [mu1_seed]mod_mu3_seed3=[mu1_fert]mod_mu3_fert3
	constraint 11 [mu1_seed]mod_mu3_seed4=[mu1_fert]mod_mu3_fert4
	constraint 12 [mu1_seed]mod_mu3_seed5=[mu1_fert]mod_mu3_fert5
	constraint 13 [mu1_seed]mod_dr_anomaly_t_1=[mu1_fert]mod_dr_anomaly_t_1
	constraint 14 [mu1_seed]mod_dr_anomaly_t_2=[mu1_fert]mod_dr_anomaly_t_2
	constraint 15 [mu1_seed]mod_dr_anomaly_t_3=[mu1_fert]mod_dr_anomaly_t_3
	constraint 16 [mu1_seed]mod_dr_anomaly_t_4=[mu1_fert]mod_dr_anomaly_t_4
	constraint 17 [mu1_seed]mod_dr_anomaly_t_5=[mu1_fert]mod_dr_anomaly_t_5


	**Table 4: Do lagged weather shocks affect risk attitudes?
	
	reg3 (mu1_seed mu2_seed mu3_seed  mod_dr_anomaly_t_1-mod_dr_anomaly_t_5 mod_mu2_see* 		mod_mu3_see* ) ///
		(mu1_fert mu2_fert mu3_fert mod_dr_anomaly_t_1-mod_dr_anomaly_t_5 mod_mu2_fer* 			mod_mu3_fer*), constraint(1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17) nolog

	*outreg2 using AP_DS_yield_lag, aster excel dec(5) ctitle(Model 3) replace

* ******************************************************************************
**#5 - determine the accumulated shock effects- do they compound the effect?
* ******************************************************************************

	capture drop tot_shockd2	
	gen tot_shockd2=0
	replace tot_shockd2=1 if mod_dr_anomaly_t_1

	capture drop tot_shockd3
	gen tot_shockd3=0
	replace tot_shockd3=1 if mod_dr_anomaly_t_1==1 & mod_dr_anomaly_t_2==1

	capture drop tot_shockd4
	gen tot_shockd4=0
	replace tot_shockd4=1 if mod_dr_anomaly_t_1==1 & mod_dr_anomaly_t_2==1 & 				mod_dr_anomaly_t_3==1

	*drop shock*_mu2*
	*drop shock*_mu3*
	*** code stops here, need to mute these drops- reece

	gen shock1_mu2_seed=tot_shockd2*mu2_seed
	gen shock2_mu2_seed=tot_shockd3*mu2_seed
	gen shock3_mu2_seed=tot_shockd4*mu2_seed

	gen shock1_mu3_seed=tot_shockd2*mu3_seed
	gen shock2_mu3_seed=tot_shockd3*mu3_seed
	gen shock3_mu3_seed=tot_shockd4*mu3_seed

	gen shock1_mu2_fert=tot_shockd2*mu2_fert
	gen shock2_mu2_fert=tot_shockd3*mu2_fert
	gen shock3_mu2_fert=tot_shockd4*mu2_fert

	gen shock1_mu3_fert=tot_shockd2*mu3_fert
	gen shock2_mu3_fert=tot_shockd3*mu3_fert
	gen shock3_mu3_fert=tot_shockd4*mu3_fert


	constraint drop 1 2 3 4 5 6 7 8 9 10 11 12 
	constraint 1 [mu1_seed]mu2_seed=[mu1_fert]mu2_fert
	constraint 2 [mu1_seed]mu3_seed=[mu1_fert]mu3_fert
	constraint 3 [mu1_seed]shock1_mu2_seed=[mu1_fert]shock1_mu2_fert
	constraint 4 [mu1_seed]shock2_mu2_seed=[mu1_fert]shock2_mu2_fert
	constraint 5 [mu1_seed]shock3_mu2_seed=[mu1_fert]shock3_mu2_fert

	constraint 6 [mu1_seed]shock1_mu3_seed=[mu1_fert]shock1_mu3_fert
	constraint 7 [mu1_seed]shock2_mu3_seed=[mu1_fert]shock2_mu3_fert
	constraint 8 [mu1_seed]shock3_mu3_seed=[mu1_fert]shock3_mu3_fert

	constraint 9 [mu1_seed]tot_shockd2=[mu1_fert]tot_shockd2
	constraint 10 [mu1_seed]tot_shockd3=[mu1_fert]tot_shockd3
	constraint 11 [mu1_seed]tot_shockd4=[mu1_fert]tot_shockd4


	*Table 4 in the document
	reg3 (mu1_seed mu2_seed mu3_seed tot_shockd2 tot_shockd3 tot_shockd4 shock1_mu2_seed 		shock2_mu2_seed shock3_mu2_seed shock1_mu3_seed shock2_mu3_seed shock3_mu3_seed) ///
		(mu1_fert mu2_fert mu3_fert tot_shockd2 tot_shockd3 tot_shockd4 shock1_mu2_fert 		shock2_mu2_fert shock3_mu2_fert shock1_mu3_fert shock2_mu3_fert shock3_mu3_fert), 		constraint(1 2 3 4 5 6 7 8 9 10 11) nolog

	*outreg2 using AP_DS_yield_compound, aster excel dec(5) ctitle(shock) replace
*/

/* END */
