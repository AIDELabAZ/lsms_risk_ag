* Project: lsms risk ag
* Created on: 2 dec 2026
* Created by: codex
* Edited on: 2 dec 2026
* Edited by: codex
* Stata v.18

* does
	* simulates the approved synthetic moment objective and rainfall errors
	* compares production moment and preference estimators on common panels
	* bootstraps the full procedure by household for selected scenarios

* assumes
	* called by projectdo.do with an isolated external output directory

********************************************************************************
**# 0 - setup
********************************************************************************

* keep the simulation and its audit log in one external location
	args			stage output
	if !inlist("`stage'", "mc_sim", "mc_check") | `"`output'"' == "" exit 198
	global			logout `"`output'"'
	cap mkdir		`"`output'"'
	cap log			close
	log using		"$logout/mc_sim", append text
	set more		off
	set rng			mt64
	display			"simulation code: $code"
	display			`"simulation output: `output'"'

* preserve the approved panel and replication counts in production
	local			production = "`stage'" == "mc_sim"
	local			reps = cond(`production', 500, 4)
	local			boot = cond(`production', 199, 19)
	local			coverage_reps = cond(`production', 100, 4)
	tempname		diagnostics
	frame create	`diagnostics'

* allow the master stage to be run again in the same session
	capture mata: mata drop mc_*()
	frame change	default
	clear

********************************************************************************
**# 1 - synthetic panels and rainfall measurement
********************************************************************************

**## 1.1 - validate the objective and solve the choice problem

* use the same named input basis in the dgp and each estimated moment equation
	mata:
	real matrix mc_basis(real matrix inputs)
	{
		real colvector f, s

		f = inputs[,1]
		s = inputs[,2]
		return((f, f:^2, s, s:^2, f:*s))
	}

	real matrix mc_moments()
	{
		// columns are the mean, variance and third central moment
		return((2.4, .2, .18 \ -.6, .10, .04 \ 2.2, .15, -.12 \
			-.5, .06, -.03 \ .15, .03, .08))
	}

	real colvector mc_truth()
	{
		return((.4 \ -.15))
	}

	real matrix mc_choices(real matrix prices)
	{
		real colvector b
		real matrix hessian

		b = mc_moments() * (1 \ -mc_truth())
		hessian = (2*b[2], b[5] \ b[5], 2*b[4])
		assert(hessian[1,1] < 0 & det(hessian) > 0)
		return((prices :- b[(1,3)]') * invsym(-hessian) * -1)
	}

	void mc_check_support()
	{
		real matrix prices, inputs

		// the price box at rho = .5 also bounds all prices at rho = 0
		prices = (1.1, 1) :+ .45 :* (-1,-1 \ -1,1 \ 1,-1 \ 1,1)
		inputs = mc_choices(prices)
		assert(min(prices) > 0 & min(inputs) > 0 & max(inputs) < 2)
		// every variance coefficient is nonnegative on the input box
		assert(min(mc_moments()[,2]) >= 0 & 1 > 0)
		printf("price support: [%9.6f, %9.6f]; input support: [%9.6f, %9.6f]\n",
			min(prices), max(prices), min(inputs), max(inputs))
		printf("minimum conditional variance on [0,2]^2: 1\n")
	}

	end

**## 1.2 - generate the common panels and the two-point innovation

* use twenty years of primitive draws and take the first four for the short panel
	mata:
	real matrix mc_primitives(real scalar households, real scalar replication)
	{
		real scalar years, n
		real colvector within_year
		real matrix household_effect

		years = 20
		n = households * years
		rseed(734811 + replication)
		within_year = mod((0::(n-1)), years) :+ 1
		household_effect = runiform(households, 1) :- .5
		return((runiform(n, 3) :* 2 :- 1, runiform(n, 1), rnormal(n, 1, 0, 1),
			household_effect # J(years,1,1), .1 :* sin(2*pi()*within_year:/4)))
	}

	// preserve the true rainfall, choices and output when changing the measured index
	real matrix mc_panel(real matrix draws, real scalar rho)
	{
		real matrix instruments, prices, inputs, moments
		real colvector difference, midpoint, up, down, probability, innovation

		instruments = draws[,2..3] + rho :* draws[,1] * (1, -1)
		prices = .3 :* instruments :+ (1.1, 1)
		inputs = mc_choices(prices)
		assert(min(inputs) > 0 & max(inputs) < 2 & min(prices) > 0)
		moments = mc_basis(inputs) * mc_moments() :+ (5, 1, -.3)
		moments[,1] = moments[,1] + draws[,6] + draws[,7] + .7 :* draws[,1]
		difference = moments[,3] :/ moments[,2]
		midpoint = sqrt(difference:^2 + 4 :* moments[,2])
		up = (midpoint + difference) :/ 2
		down = (midpoint - difference) :/ 2
		probability = down :/ midpoint
		assert(min(moments[,2]) > 0 & min(probability) > 0 & max(probability) < 1)
		assert(max(abs(probability:*up - (1:-probability):*down)) < 1e-12)
		assert(max(abs(probability:*up:^2 + (1:-probability):*down:^2 - moments[,2])) < 1e-12)
		assert(max(abs(probability:*up:^3 - (1:-probability):*down:^3 - moments[,3])) < 1e-12)
		innovation = up :* (draws[,4] :< probability) :- down :* (draws[,4] :>= probability)
		// f, s, zf, zs, pf, ps, output, innovation, m2, m3, rainfall, normal noise
		return((inputs, instruments, prices, moments[,1] + innovation, innovation,
			moments[,2..3], draws[,1], draws[,5]))
	}

	real colvector mc_rain(real matrix panel, real scalar scenario)
	{
		real colvector rain, noise
		real rowvector scale

		rain = panel[,11]
		scale = (0, .25, .5, 1, .25, .5, 1) :/ sqrt(3)
		noise = scale[scenario] :* panel[,12]
		if (scenario <= 4) return(rain + noise)
		return(rain + .3 :* (rain:^2 :- 1/3) + (1 :+ .5 :* rain) :* noise)
	}

	end

********************************************************************************
**# 2 - moment equations and preference recovery
********************************************************************************

**## 2.1 - project out household and year effects

* balanced panels use household-major order, including resampled household copies
	mata:
	real matrix mc_within(real matrix values, real scalar years, real scalar household, real scalar year)
	{
		real matrix result, block
		real scalar col

		result = values
		for (col=1; col<=cols(values); col++) {
			block = rowshape(values[,col], rows(values)/years)
			if (household) block = block :- rowsum(block) :/ years
			if (year) block = block :- mean(block)
			result[,col] = vec(block')
		}
		return(result)
	}

	// condition rank and relevance on the actual controls in all five first stages
	real rowvector mc_first_stage(real matrix inputs, real matrix excluded, real matrix control)
	{
		real matrix x, z, predicted
		real colvector singular
		real scalar min_sv

		x = inputs - control * qrsolve(control, inputs)
		z = excluded - control * qrsolve(control, excluded)
		predicted = z * qrsolve(z, x)
		singular = svdsv(predicted :/ sqrt(colsum(x:^2)))
		min_sv = min(singular)
		return((sum(singular :> 1e-10), min_sv,
			min(1 :- colsum((x-predicted):^2) :/ colsum(x:^2))))
	}

	end

**## 2.2 - obtain common preference slopes using both margins

* put each derivative in the affine basis (constant, f, s)
	mata:
	real matrix mc_derivative(real matrix coefficients, real scalar margin)
	{
		if (margin == 1) return((coefficients[1,] \ 2:*coefficients[2,] \ coefficients[5,]))
		return((coefficients[3,] \ coefficients[5,] \ 2:*coefficients[4,]))
	}

	// use the constrained identity-weighted fit to initialize the feasible SUR fit
	real colvector mc_slopes(real matrix fert, real matrix seed, real matrix gram,
		real matrix weight)
	{
		real matrix normal, cross_margin
		real colvector rhs

		cross_margin = quadcross(fert[,2..3], gram * seed[,2..3])
		normal = weight[1,1] :* quadcross(fert[,2..3], gram * fert[,2..3]) +
			weight[2,2] :* quadcross(seed[,2..3], gram * seed[,2..3]) +
			weight[1,2] :* (cross_margin + cross_margin')
		rhs = weight[1,1] :* quadcross(fert[,2..3], gram * fert[,1]) +
			weight[2,2] :* quadcross(seed[,2..3], gram * seed[,1]) +
			weight[1,2] :* (quadcross(fert[,2..3], gram * seed[,1]) +
			quadcross(seed[,2..3], gram * fert[,1]))
		return(cholsolve(normal, rhs))
	}

	real rowvector mc_preferences(real matrix coefficients, real matrix gram,
		real matrix prices, real scalar sur, | real matrix initial_weight)
	{
		real matrix fert, seed, errors, covariance
		real colvector theta, singular

		fert = mc_derivative(coefficients, 1)
		seed = mc_derivative(coefficients, 2)
		fert[,1] = fert[,1] - prices[,1]
		seed[,1] = seed[,1] - prices[,2]
		if (args() < 5) initial_weight = I(2)
		theta = mc_slopes(fert, seed, gram, initial_weight)
		if (hasmissing(theta)) return((., ., 2))
		if (sur) {
			errors = (fert[,1] - fert[,2..3] * theta, seed[,1] - seed[,2..3] * theta)
			covariance = quadcross(errors, gram * errors)
			singular = svdsv(covariance)
			if (min(singular) <= 1e-12 * max(singular) | max(singular) < 1e-24) return((., ., 3))
			theta = mc_slopes(fert, seed, gram, invsym(covariance/max(singular)))
		}
		if (hasmissing(theta)) return((., ., 2))
		return((2*theta[1], -6*theta[2], 0))
	}

	end

**## 2.3 - gate estimation on pointwise oracle and derivative checks

* use observed prices directly to verify the choice problem independently
	mata:
	real rowvector mc_oracle(real matrix panel)
	{
		real matrix affine, b, fert, seed, numerical, perturb
		real colvector theta
		real scalar k, step

		b = mc_moments()
		affine = J(rows(panel), 1, 1), panel[,1..2]
		fert = affine * mc_derivative(b, 1)
		seed = affine * mc_derivative(b, 2)
		fert[,1] = fert[,1] - panel[,5]
		seed[,1] = seed[,1] - panel[,6]
		assert(max(abs((fert[,1] - fert[,2..3]*mc_truth()) \
			(seed[,1] - seed[,2..3]*mc_truth()))) < 1e-12)
		theta = qrsolve((fert[,2..3] \ seed[,2..3]), (fert[,1] \ seed[,1]), k)
		assert(k == 2 & max(abs(theta-mc_truth())) < 1e-10)
		step = 1e-5
		for (k=1; k<=2; k++) {
			perturb = (k==1, k==2) :* step
			numerical = (mc_basis(panel[1..10,1..2] :+ perturb) -
				mc_basis(panel[1..10,1..2] :- perturb)) * b :/ (2*step)
			assert(max(abs(numerical-affine[1..10,]*mc_derivative(b,k))) < 1e-9)
		}
		return((2*theta[1], -6*theta[2], 0))
	}

	end

**## 2.4 - fit estimators on the same observations and basis

* the five endogenous regressors are an invertible affine basis transform of the
* excluded terms, so their projections equal the observed within regressors
	mata:
	real matrix mc_design(real matrix panel, real scalar years, real scalar scenario)
	{
		real matrix base
		real colvector rain

		rain = mc_rain(panel, scenario)
		base = (mc_basis(panel[,1..2]), rain, rain:^2, panel[,7])
		return((base, mc_within(base, years, 1, 0)))
	}

	real matrix mc_fit(real matrix panel, real matrix design, real matrix prices, real scalar years,
		real rowvector diagnostics, real scalar check, real scalar bootstrap)
	{
		real matrix excluded, base, within, pooled, moments, residuals, pooled_x, normal
		real matrix b, beta, gram, gram_affine, fits, affine
		real colvector rain, innovation, outcome
		real scalar n

		base = design[,1..8]
		within = mc_within(design[,9..16], years, 0, 1)
		rain = base[,6]
		n = rows(base)
		fits = J(8, 4, .)
		if (check) {
			excluded = mc_basis(panel[,3..4])
			diagnostics = (mc_first_stage(base[,1..5], excluded, (J(n,1,1), rain, rain:^2)),
				mc_first_stage(within[,1..5], mc_within(excluded, years, 1, 1), within[,6..7]))
			assert(diagnostics[3] > 1-1e-10 & diagnostics[6] > 1-1e-10)
		}
		// projections of the outcomes onto the within regressors factor out both fixed effects
		outcome = within[,8]
		within = within[,1..7]
		normal = cross(within, within)
		b = cholsolve(normal, cross(within, outcome))
		if (hasmissing(b)) {
			fits[,3] = J(rows(fits), 1, 1)
			return(fits)
		}
		residuals = outcome - within*b
		moments = (residuals:^2, residuals:^3)
		if (!bootstrap) {
			innovation = panel[,8]
			outcome = base[,8] :- mean(base[,8])
			moments = (moments, innovation:^2, innovation:^3, outcome:^2, outcome:^3)
		}
		beta = cholsolve(normal, cross(within, moments))
		pooled_x = mc_within(base[,1..7], years, 0, 1)
		pooled = cholsolve(cross(pooled_x, pooled_x), cross(pooled_x, moments[,1..2]))

		// cross-products with and without freely estimated margin intercepts
		affine = J(n,1,1), panel[,1..2]
		gram_affine = cross(affine, affine) / n
		gram = gram_affine
		gram[2..3,2..3] = gram[2..3,2..3] - gram[2..3,1]*gram[1,2..3]
		gram[1,] = J(1,3,0)
		gram[,1] = J(3,1,0)
		fits[1,1..3] = mc_preferences((b, beta)[1..5,1..3], gram, prices, 1)
		// preserve the manuscript's input-standardized preliminary SUR weights
		// the second GLS pass converts back to original units
		fits[2,1..3] = mc_preferences((b, pooled)[1..5,], gram, prices, 1)
		fits[3,1..3] = mc_preferences((b, beta)[1..5,1..3], gram, J(3,2,0), 1,
			diag((gram[2,2], gram[3,3])))
		fits[4,1..3] = fits[1,1..3]
		fits[5,1..3] = mc_preferences((b, beta)[1..5,1..3], gram_affine, prices, 0)
		fits[6,1..3] = mc_preferences((b, pooled)[1..5,], gram, J(3,2,0), 1)
		if (!bootstrap) {
			fits[7,1..3] = mc_preferences((b, beta[,3..4])[1..5,], gram, prices, 1)
			fits[8,1..3] = mc_preferences((b, beta[,5..6])[1..5,], gram, prices, 1)
			fits[1,4] = mean((moments[,1] - mc_within(moments[,1], years, 1, 1) + within*beta[,1]) :< 0)
			fits[2,4] = mean((moments[,1] - mc_within(moments[,1], years, 0, 1)
				+ pooled_x*pooled[,1]) :< 0)
		fits[3..5,4] = J(3,1,fits[1,4])
			fits[6,4] = fits[2,4]
			fits[7,4] = mean((moments[,3] - mc_within(moments[,3], years, 1, 1) + within*beta[,3]) :< 0)
		}
		return(fits)
	}
	end


********************************************************************************
**# 3 - run the paired experiment
********************************************************************************

**## 3.1 - full household resampling and interval construction

* use common household draws across all methods and selected weather scenarios
	mata:
	real matrix mc_bootstrap(real matrix panel, real scalar years, real rowvector scenarios,
		real matrix households, real matrix point, real matrix prices)
	{
		real matrix estimates, fit, coverage, ids, design
		real colvector index, sample
		real rowvector unused, target
		real scalar n, b, j, k, i, good, lo, hi

		n = rows(panel)/years
		unused = J(1,6,.)
		target = (.8, .9)
		ids = (J(n,1,1) # (1..years)) + ((0::(n-1)) # J(1,years,years))
		coverage = J(8*cols(scenarios), 3, .)
		for (j=1; j<=cols(scenarios); j++) {
			design = mc_design(panel, years, scenarios[j])
			estimates = J(cols(households), 12, .)
			for (b=1; b<=cols(households); b++) {
				sample = households[,b]
				index = vec(ids[sample,]')
				fit = mc_fit(panel[index,1..2], design[index,], prices, years, unused, 0, 1)
				estimates[b,] = vec(fit[1..6,1..2]')'
			}
			for (k=1; k<=6; k++) {
				i = (j-1)*8 + k
				good = sum(estimates[,(2*k-1)] :< .)
				coverage[i,3] = good
				if (point[8*(scenarios[j]-1)+k,3] != 0 | good < ceil(.95*cols(households))) continue
				lo = max((1, floor(.025*(good+1))))
				hi = min((good, ceil(.975*(good+1))))
				for (b=1; b<=2; b++) {
					sample = sort(select(estimates[,(2*k-2+b)], estimates[,(2*k-2+b)] :< .), 1)
					coverage[i,b] = (sample[lo] <= target[b] & target[b] <= sample[hi])
				}
			}
		}
		return(coverage)
	}

	end

**## 3.2 - collect validation and summary statistics on common draws

* check innovation errors in eight cells defined by signs of the choice environment
	mata:
	real matrix mc_empirical(real matrix panel)
	{
		real colvector cells, selected, innovation
		real matrix discrepancy, result
		real scalar i

		innovation = panel[,8]
		discrepancy = (innovation, innovation:^2 - panel[,9], innovation:^3 - panel[,10])
		cells = 1 :+ (panel[,3] :> 0) + 2 :* (panel[,4] :> 0) + 4 :* (panel[,11] :> 0)
		result = J(8, 3, .)
		for (i=1; i<=8; i++) {
			selected = (cells :== i)
			if (sum(selected)) result[i,] = mean(select(discrepancy, selected))
		}
		return(result)
	}

	// export in-memory results to Stata frames for checked aggregation
	void mc_store(real matrix values, string scalar variables)
	{
		string rowvector names

		names = tokens(variables)
		st_addobs(rows(values))
		st_store(., st_addvar("double", names), values)
	}

	void mc_run(real scalar reps, real scalar boot, real scalar coverage_reps)
	{
		real scalar n, replication, years, rho, scenario, start, i, j, h, b, total, b_req
		real matrix draws, panel, estimates, fit, intervals, households, stats, moment_stats, index, affine, prices
		real rowvector first_stage, oracle, active, years_options
		string scalar origin

		n = 1000
		total = reps * 2 * 2 * 7
		estimates = J(total*9, 13, .)
		stats = J(total, 10, .)
		moment_stats = J(reps*4*8, 6, .)
		i = j = h = 0
		first_stage = J(1,6,.)
		years_options = (4,20)
		mc_check_support()
		printf("1000 households; %g Monte Carlo draws; %g household bootstrap draws per selected replication\n",
			reps, boot)
		for (replication=1; replication<=reps; replication++) {
			draws = mc_primitives(n, replication)
			if (replication <= coverage_reps) {
				rseed(839370 + replication)
				households = ceil(n :* runiform(n, boot))
			}
			for (start=1; start<=cols(years_options); start++) {
				years = years_options[start]
				index = (0::(n-1)) # J(1,years,20) + J(n,1,1) # (1..years)
				for (rho=0; rho<=.5; rho=rho+.5) {
					panel = mc_panel(draws[vec(index'),], rho)
					affine = J(rows(panel),1,1), panel[,1..2]
					prices = qrsolve(affine, panel[,5..6])
					assert(max(abs(panel[,5..6] - affine*prices)) < 1e-12)
					oracle = mc_oracle(panel)
					moment_stats[|h+1,1 \ h+8,6|] =
						(J(8,1,years), J(8,1,rho), (1::8), mc_empirical(panel))
					h = h + 8
					fit = J(7*8, 4, .)
					for (scenario=1; scenario<=7; scenario++) {
						fit[|8*(scenario-1)+1,1 \ 8*scenario,4|] =
							mc_fit(panel, mc_design(panel, years, scenario), prices, years, first_stage, 1, 0)
						stats[++j,] = (years, rho, scenario, replication, first_stage)
					}
					// fix the coverage subset before looking at any comparative results
					active = J(1,0,.)
					if (rho == 0) active = 1
					if (rho == .5 & years == 20) active = 4
					if (replication <= coverage_reps & cols(active)) {
						intervals = mc_bootstrap(panel, years, active, households, fit, prices)
					}
					for (scenario=1; scenario<=7; scenario++) {
						for (b=1; b<=8; b++) {
							b_req = 0
							if (replication<=coverage_reps & b<=6 & any(active:==scenario)) b_req = boot
							estimates[++i,1..10] = (years, rho, scenario, replication, b,
								fit[8*(scenario-1)+b,], b_req)
							if (b_req) {
								estimates[i,11..13] = intervals[(sum(active:<scenario))*8+b,]
							}
						}
						estimates[++i,1..10] = (years, rho, scenario, replication, 9, oracle, ., 0)
					}
				}
			}
			if (replication==1 | mod(replication,25)==0 | replication==reps) {
				printf("completed Monte Carlo replication %g of %g\n", replication, reps)
				displayflush()
			}
		}
		assert(i == rows(estimates) & j == rows(stats) & h == rows(moment_stats))
		origin = st_framecurrent()
		mc_store(estimates,
			"years rho scenario replication method ap ds status negative_variance boot_requested cover_ap cover_ds boot_success")
		st_framecurrent(st_local("diagnostics"))
		mc_store(stats, "years rho scenario replication rank_raw sv_raw r2_raw rank_fe sv_fe r2_fe")
		st_framecurrent(st_local("innovation_checks"))
		mc_store(moment_stats, "years rho cell error_mean error_variance error_third")
		st_framecurrent(origin)
	}
	end

* execute the validated oracle, moment estimation and resampling on each panel
	tempname		innovation_checks
	frame create	`innovation_checks'
	timer clear		2
	timer on		2
	mata:			mc_run(`reps', `boot', `coverage_reps')
	timer off		2
	timer list		2

********************************************************************************
**# 4 - summarize, validate and export
********************************************************************************

**## 4.1 - verify the moment and first-stage checks

* report empirical moment discrepancies and Monte Carlo standard errors by cell
	frame change	`innovation_checks'
	collapse		(mean) error_mean error_variance error_third ///
				(sd) sd_mean=error_mean sd_variance=error_variance sd_third=error_third ///
				(count) draws=error_mean, by(years rho cell)
	foreach moment in mean variance third {
		gen double	mcse_`moment' = sd_`moment' / sqrt(draws)
	}
	drop			sd_*
	isid			years rho cell
	assert			draws == `reps'
	if `production' {
		foreach moment in mean variance third {
			assert		abs(error_`moment') <= 6 * mcse_`moment'
		}
	}
	format			error_* mcse_* %9.5f
	list,			sepby(years rho) noobs abbreviate(16)
	frame change	default
	frame drop		`innovation_checks'

* retain minima and count failures across every panel in each scenario
	frame change	`diagnostics'
	isid			years rho scenario replication
	gen byte		rank_failure = rank_raw < 5 | rank_fe < 5
	collapse		(mean) rank_failure ///
				(min) rank_raw sv_raw r2_raw rank_fe sv_fe r2_fe ///
				(count) replications=replication, by(years rho scenario)
	assert			_N == 28 & replications == `reps'
	assert			rank_failure == 0 & r2_raw > 1-1e-10 & r2_fe > 1-1e-10
	isid			years rho scenario
	compress
	save			`"`output'/mc_sim_diagnostics.dta"', replace
	frame change	default
	frame drop		`diagnostics'

**## 4.2 - point performance and interval coverage

* compare each rainy measurement scenario with its clean counterpart in the same draw
	isid			years rho scenario replication method
	assert			_N == `reps' * 2 * 2 * 7 * 9
	assert			inlist(status, 0, 1, 2, 3)
	assert			missing(ap, ds) == (status != 0)
	assert			abs(ap-.8) < 1e-10 & abs(ds-.9) < 1e-10 if method == 9
	assert			inrange(boot_success, 0, boot_requested) if boot_requested > 0
	assert			inrange(cover_ap, 0, 1) & inrange(cover_ds, 0, 1) if !missing(cover_ap)
	by years rho method replication (scenario), sort: assert scenario[1] == 1
	foreach measure in ap ds {
		local		target = cond("`measure'" == "ap", .8, .9)
		by years rho method replication (scenario): ///
			gen double	change_`measure' = `measure' - `measure'[1]
		gen double	bias_`measure' = `measure' - `target'
		gen double	mse_`measure' = bias_`measure'^2
		gen double	sign_`measure' = `measure' <= 0 if `measure' < .
	}
	gen byte		stage1_failure = status == 1
	gen byte		foc_failure = status == 2
	gen byte		sur_failure = status == 3
	gen byte		bootstrap_panel = boot_requested > 0
	gen byte		interval_success = cover_ap < .
	collapse		(mean) bias_* mse_* sign_* change_* cover_* negative_variance ///
				(sum) stage1_failure foc_failure sur_failure bootstrap_panel ///
				interval_success boot_requested boot_success ///
				(sd) sd_ap=bias_ap sd_ds=bias_ds sd_mse_ap=mse_ap sd_mse_ds=mse_ds ///
				sd_change_ap=change_ap sd_change_ds=change_ds ///
				(count) replications=replication successful=ap pairs=change_ap, ///
				by(years rho scenario method)
	assert			replications == successful + stage1_failure + foc_failure + sur_failure
	assert			interval_success <= bootstrap_panel & boot_success <= boot_requested
	assert			bootstrap_panel == `coverage_reps' if method <= 6 & ///
				((rho == 0 & scenario == 1) | (rho == .5 & years == 20 & scenario == 4))
	assert			bootstrap_panel == 0 if method > 6 | ///
				!((rho == 0 & scenario == 1) | (rho == .5 & years == 20 & scenario == 4))
	foreach measure in ap ds {
		gen double	mcse_bias_`measure' = sd_`measure' / sqrt(successful)
		gen double	rmse_`measure' = sqrt(mse_`measure')
		gen double	mcse_rmse_`measure' = sd_mse_`measure' / ///
				(2 * rmse_`measure' * sqrt(successful))
		gen double	mcse_sign_`measure' = sqrt(sign_`measure' * (1-sign_`measure') / successful)
		gen double	mcse_change_`measure' = sd_change_`measure' / sqrt(pairs)
		gen double	mcse_cover_`measure' = ///
				sqrt(cover_`measure' * (1-cover_`measure') / interval_success)
	}
	drop			sd_* mse_*

* encode estimator and measurement designs directly in the result table
	label define	mc_method 1 "fe residual moments, cost adjusted" ///
				2 "iv-fe mean, pooled residual moments, cost adjusted" ///
				3 "task 1 model 1, gross returns" ///
				4 "iv-fe residual moments, cost adjusted" ///
				5 "iv-fe residual moments, exact foc stacked ls" ///
				6 "iv-fe mean, pooled residual moments, gross returns" ///
				7 "iv-fe true innovation powers, cost adjusted" ///
				8 "iv-fe centered outcome powers, cost adjusted" ///
				9 "oracle, exact foc stacked ls", replace
	label define	mc_scenario 1 "true rainfall" 2 "classical 0.25" 3 "classical 0.5" ///
				4 "classical 1" 5 "nonclassical 0.25" 6 "nonclassical 0.5" ///
				7 "nonclassical 1", replace
	label values	method mc_method
	label values	scenario mc_scenario
	label var	negative_variance "Mean fraction of negative fitted second moments"
	label var	pairs "Successful matched estimates with true rainfall"
	label var	interval_success "Replications with usable full-procedure intervals"
	label var	boot_success "Successful bootstrap draws across selected replications"

**## 4.3 - export the compact summary and rainfall sensitivity figure

* plot the change in the cost-adjusted iv-fe estimates relative to true rainfall
	isid			years rho scenario method
	assert			_N == 2 * 2 * 7 * 9
	compress
	save			`"`output'/mc_sim_results.dta"', replace
	keep if			method == 4
	preserve
	foreach measure in ap ds {
		gen double	lo_`measure' = change_`measure' - 1.96 * mcse_change_`measure'
		gen double	hi_`measure' = change_`measure' + 1.96 * mcse_change_`measure'
	}
	local			graphs
	foreach years in 4 20 {
		foreach measure in ap ds {
			local	measure_label = upper("`measure'")
			twoway	(rcap lo_`measure' hi_`measure' scenario if years == `years' & rho == 0, ///
						lcolor(navy%55)) ///
					(connected change_`measure' scenario if years == `years' & rho == 0, ///
						sort color(navy) msymbol(O) msize(small)) ///
					(rcap lo_`measure' hi_`measure' scenario if years == `years' & rho == .5, ///
						lcolor(maroon%55)) ///
					(connected change_`measure' scenario if years == `years' & rho == .5, ///
						sort color(maroon) msymbol(D) msize(small)), ///
					yline(0, lcolor(gs10) lpattern(dash)) xline(4.5, lcolor(gs12) lpattern(solid)) ///
					xlabel(1 "True" 2 "0.25" 3 "0.5" 4 "1" 5 "0.25" 6 "0.5" 7 "1", labsize(small) nogrid) ///
					xtitle("True | Classical error | Nonclassical error", size(small)) ///
					ytitle("Paired mean change in `measure_label'", size(small)) ///
					title("T = `years'", size(medsmall)) ///
					legend(off) ylabel(, angle(horizontal) labsize(small) nogrid) ///
					scheme(stcolor) name(mc_`measure'_`years', replace) nodraw
			local	graphs `graphs' mc_`measure'_`years'
		}
	}
	graph combine	`graphs', cols(2) xsize(10) ysize(7) ///
				title("Rainfall measurement and recovered preferences") ///
				note("Circles show {&rho} = 0. Diamonds show {&rho} = 0.5." ///
				"Error SD is relative to the population rainfall SD. Bars show 95% Monte Carlo intervals.", size(small)) ///
				scheme(stcolor)
	graph export	`"`output'/mc_sim_rainfall.png"', replace width(2000)
	restore

* confirm the checked summary artifacts and close the audit log
	foreach artifact in mc_sim_diagnostics.dta mc_sim_results.dta mc_sim_rainfall.png {
		confirm file	`"`output'/`artifact'"'
	}
	display			"mc_sim completed"
	log close

/* END */
