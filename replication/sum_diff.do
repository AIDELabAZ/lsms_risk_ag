* project: lsms risk ag
* created on: 2 dec 2026
* created by: codex
* edited on: 2 dec 2026
* edited by: codex
* Stata v.18

* does
	* matches wave 1 daily rainfall products by household and original calendar date
	* exports full-support summaries and a lower-triangular density figure per country

* assumes
	* projectdo.do sum_diff sets the input root and isolated output paths
	* authorized household-linked daily precipitation totals in mm
	* product-specific daily accumulation windows are inherited from the extracts

************************************************************************
**# 0 - setup
************************************************************************

* identify the worktree and open the task audit log
	cap log close
	log using		"$logout/sum_diff", append text
	display			"code: $code"
	display			"input: $data/weather_data"
	display			"output: $export"
	set scheme		stcolor

* map the six products using the weather converter filenames and replication labels
	local			suffixes arc2rf chirpsrf cpcrf erarf merrarf tamsatrf
	local			products ARC2 CHIRPS CPC ERA5 MERRA-2 TAMSAT
	local			root "$data/weather_data"
	local			countries : dir "`root'" dirs "*"
	local			limit 25
	local			step .05
	tempname		summary result support source bench
	tempfile		stats

************************************************************************
**# 1 - date and household matching in mata
************************************************************************

	mata:

	struct sum_diff_product {
		string colvector ids
		real colvector dates
		real matrix rain
	}

	struct sum_diff_product scalar sum_diff_empty()
	{
		struct sum_diff_product scalar p

		p.ids = J(0, 1, "")
		p.dates = J(0, 1, .)
		return(p)
	}

	// Restore the calendar from converter labels and the documented seasonal rename.
	real scalar sum_diff_date(string scalar digits, real scalar seasonal)
	{
		real scalar y, m, d, date

		y = strtoreal(substr(digits, 1, 4))
		m = strtoreal(substr(digits, 5, 2))
		d = strtoreal(substr(digits, 7, 2))
		if (seasonal) {
			assert(1 <= m & m <= 7)
			if (m <= 2) m = m + 10
			else {
				m = m - 2
				y = y + 1
			}
		}
		date = mdy(m, d, y)
		assert(!missing(date))
		return(date)
	}

	// Read each wide file in its stored order and deduplicate only identical rows.
	struct sum_diff_product scalar sum_diff_read(string scalar id, real scalar seasonal,
			string scalar audit)
	{
		struct sum_diff_product scalar p
		real scalar j, date, label_date, negatives, observed, dry, large, minimum, maximum
		real colvector columns, keep, values
		string scalar name, label

		if (st_isnumvar(id)) {
			values = st_data(., id)
			assert(all(values :== floor(values)) & max(values) < 9e15)
			p.ids = strtrim(strofreal(values, "%21.0f"))
		}
		else p.ids = st_sdata(., id)
		assert(all(p.ids :!= ""))

		columns = J(st_nvar() - 1, 1, .)
		p.dates = columns
		date = 0
		for (j = 1; j <= st_nvar(); j++) {
			name = st_varname(j)
			if (name == id) continue
			if (!regexm(name, "^rf_[0-9]{8}$")) {
				errprintf("unrecognized daily column: %s\n", name)
				_error(3498)
			}
			columns[++date] = j
			p.dates[date] = sum_diff_date(substr(name, 4, 8), seasonal)
			label = st_varlabel(j)
			if (regexm(label, "^rf_([0-9]{4})[.]([0-9]{2})[.]([0-9]{2})$")) {
				label_date = sum_diff_date(regexs(1) + regexs(2) + regexs(3), 0)
				if (label_date != p.dates[date]) {
					errprintf("calendar mismatch: %s labeled %s\n", name, label)
					_error(3498)
				}
			}
		}
		assert(rows(uniqrows(p.dates)) == rows(p.dates))
		p.rain = st_data(., columns')
		keep = J(rows(p.ids), 1, 1)
		for (j = 2; j <= rows(p.ids); j++) {
			if (p.ids[j] != p.ids[j-1]) continue
			if (any(p.rain[j,.] :!= p.rain[j-1,.])) {
				errprintf("conflicting daily rainfall rows for a repeated household identifier\n")
				_error(3498)
			}
			keep[j] = 0
		}
		if (!all(keep)) {
			p.ids = select(p.ids, keep)
			p.rain = select(p.rain, keep)
		}
		assert(rows(uniqrows(p.ids)) == rows(p.ids))

		// Count missing cells and audit range without materializing another wide matrix.
		negatives = observed = dry = large = 0
		minimum = maximum = .
		for (j = 1; j <= cols(p.rain); j++) {
			values = p.rain[.,j]
			negatives = negatives + sum(values :< 0)
			observed = observed + sum(values :< .)
			dry = dry + sum(values :== 0)
			large = large + sum((values :> 1000) :& (values :< .))
			minimum = min((minimum, min(values)))
			maximum = max((maximum, max(values)))
		}
		st_matrix(audit, (rows(p.ids), cols(p.rain), min(p.dates), max(p.dates),
			rows(p.ids)*cols(p.rain) - observed, negatives, dry,
			minimum, maximum, st_nobs()-rows(p.ids), large))

		// Keep positive extremes and require identification of negative codes.
		if (negatives) {
			errprintf("rainfall range %18.10g to %18.10g, %12.0g negative cells\n",
				minimum, maximum, negatives)
			_error(3498)
		}
		return(p)
	}

	// Index observations against the union of wave 1 households and calendar dates.
	real colvector sum_diff_index(transmorphic vector key, transmorphic vector universe)
	{
		transmorphic scalar index
		real scalar j
		real colvector result

		if (eltype(universe) == "string") index = asarray_create("string", 1)
		else index = asarray_create("real", 1)
		for (j = 1; j <= rows(universe); j++) asarray(index, universe[j], j)
		result = J(rows(universe), 1, 0)
		for (j = 1; j <= rows(key); j++) result[asarray(index, key[j])] = j
		return(result)
	}

	// Extract one product on a union date, retaining missing households as missing.
	real colvector sum_diff_day(struct sum_diff_product scalar p, real colvector h,
			real scalar j)
	{
		real colvector values, present

		values = J(rows(h), 1, .)
		if (j) {
			present = selectindex(h :> 0)
			values[present] = p.rain[h[present], j]
		}
		return(values)
	}

	// Accumulate full-support moments and six-product coverage before choosing bandwidth.
	real matrix sum_diff_coverage(struct sum_diff_product vector p, string scalar audit)
	{
		string colvector ids
		real colvector dates, common_hh, seen, pair_n, pair_sum, pair_sq, common_days
		real matrix h, t, rain
		real scalar i, a, b, pair, n, total, bandwidth
		real colvector d

		ids = J(0, 1, "")
		dates = J(0, 1, .)
		for (a = 1; a <= 6; a++) {
			ids = ids \ p[a].ids
			dates = dates \ p[a].dates
		}
		ids = uniqrows(ids)
		dates = uniqrows(dates)
		h = J(rows(ids), 6, 0)
		t = J(rows(dates), 6, 0)
		for (a = 1; a <= 6; a++) {
			h[.,a] = sum_diff_index(p[a].ids, ids)
			t[.,a] = sum_diff_index(p[a].dates, dates)
		}
		common_hh = J(rows(ids), 1, 0)
		common_days = J(rows(dates), 1, 0)
		pair_n = pair_sum = pair_sq = J(15, 1, 0)
		total = 0
		for (i = 1; i <= rows(dates); i++) {
			rain = J(rows(ids), 6, .)
			for (a = 1; a <= 6; a++) rain[.,a] = sum_diff_day(p[a], h[.,a], t[i,a])
			seen = rowmissing(rain) :== 0
			n = sum(seen)
			common_days[i] = n > 0
			total = total + n
			common_hh = common_hh :| seen
			pair = 0
			for (b = 2; b <= 6; b++) {
				for (a = 1; a < b; a++) {
					pair++
					d = rain[.,a] - rain[.,b]
					pair_n[pair] = pair_n[pair] + sum(d :< .)
					pair_sum[pair] = pair_sum[pair] + quadcolsum(d)
					pair_sq[pair] = pair_sq[pair] + quadcross(d, d)
				}
			}
		}
		n = sum(pair_n)
		bandwidth = .2
		if (n > 1) {
			bandwidth = .9 * sqrt(max((0, (sum(pair_sq) - sum(pair_sum)^2/n)/(n-1)))) *
				n^(-.2)
			bandwidth = max((.2, ceil(bandwidth/.1)*.1))
		}
		st_matrix(audit, (rows(ids), rows(dates), min(dates), max(dates),
			total, sum(common_hh), sum(common_days),
			min(select(dates, common_days)), max(select(dates, common_days)), bandwidth))

		return((dates, t, J(rows(dates), 1, .)) \
			(J(rows(ids), 1, .), h, J(rows(ids), 1, .)) \
			(pair_n, pair_sum, pair_sq, J(15, 5, .)))
	}

	// Find the first sorted value at or above a cut point.
	real scalar sum_diff_lower(real colvector x, real scalar cutoff)
	{
		real scalar lo, hi, mid

		lo = 1
		hi = rows(x) + 1
		while (lo < hi) {
			mid = floor((lo + hi)/2)
			if (x[mid] < cutoff) lo = mid + 1
			else hi = mid
		}
		return(lo)
	}

	// Find an exact order statistic using the frequency of each lattice interval.
	real scalar sum_diff_rank(real colvector x, real colvector interval,
			real colvector cumulative, real scalar first, real scalar zero,
			real scalar rank)
	{
		real scalar j, target, offset
		real colvector values

		j = sum_diff_lower(cumulative, rank)
		target = first + j - 1
		offset = rank
		if (j > 1) offset = offset - cumulative[j-1]
		if (target == 0) {
			if (offset <= zero) return(0)
			offset = offset - zero
		}
		values = select(x, interval :== target)
		if (min(values) == max(values)) return(values[1])
		_sort(values, 1)
		return(values[offset])
	}

	// Use the empirical quantile definition used by Stata's default _pctile.
	real scalar sum_diff_quantile(real colvector x, real colvector interval,
			real colvector cumulative, real scalar first, real scalar zero,
			real scalar n, real scalar prob)
	{
		real scalar rank, lower

		rank = n*prob
		lower = sum_diff_rank(x, interval, cumulative, first, zero, ceil(rank))
		if (rank != floor(rank)) return(lower)
		return((lower + sum_diff_rank(x, interval, cumulative, first, zero, rank+1))/2)
	}

	// Record counts and fractional positions in each interval. Linear allocation
	// preserves the triangular KDE where evaluation points and bandwidths align.
	real matrix sum_diff_buckets(real colvector x, real colvector interval,
			real scalar step, real scalar first, real scalar last, real scalar zero)
	{
		real matrix buckets
		real scalar i, j

		buckets = J(last-first+1, 2, 0)
		if (zero) buckets[1-first,1] = zero
		for (i = 1; i <= rows(x); i++) {
			j = interval[i]-first+1
			buckets[j,1] = buckets[j,1] + 1
			buckets[j,2] = buckets[j,2] + (x[i]/step - interval[i])
		}
		return(buckets)
	}

	// Guard nodes pool the far tails outside even the doubled kernel bandwidth.
	real matrix sum_diff_weights(real matrix buckets, real scalar first,
			real scalar step, real scalar edge)
	{
		real matrix grid
		real scalar i, left, right, final

		final = 2*edge+1
		grid = ((-edge::edge) :* step, J(final, 1, 0))
		for (i = 1; i <= rows(buckets); i++) {
			left = min((final, max((1, first+i+edge))))
			right = min((final, max((1, first+i+edge+1))))
			grid[left,2] = grid[left,2] + buckets[i,1] - buckets[i,2]
			grid[right,2] = grid[right,2] + buckets[i,2]
		}
		assert(abs(sum(grid[.,2])-sum(buckets[.,1])) < .0001)
		assert(min(grid[.,2]) >= -1e-8)
		return(grid)
	}


	// Gather one pair at a time, check the second pass against independent pooled
	// counts and moments, then compare both subtraction directions on matched rows.
	void sum_diff_pair(struct sum_diff_product vector p, real matrix maps,
			real scalar days, real scalar households, real scalar a, real scalar b,
			real scalar h, real scalar limit, real scalar step, string scalar audit,
			string scalar benchmark, real matrix weights)
	{
		real scalar pair, i, n, last, zero, dry, expected, checked
		real scalar j, width, point, block, stop, first_bucket, last_bucket
		real colvector x, nonzero, dates, present, ever, arows, brows, aday, bday
		real colvector sample, window, valid, flat, matched, counts
		real colvector interval, cumulative
		real rowvector quantiles
		real matrix exact, ra, rb, d, buckets
		real scalar avg_signed, avg_absolute, tails, varies

		pair = (b-2)*(b-1)/2 + a
		expected = maps[days+households+pair,1]
		weights = J(0, 2, .)
		st_matrix(benchmark, J(5, 3, .))
		if (!expected) {
			st_matrix(audit, (0, 0, 0, J(1, 14, .)))
			return
		}

		// Intersect keys before extracting blocks of household-days.
		arows = maps[|days+1,a+1 \ days+households,a+1|]
		brows = maps[|days+1,b+1 \ days+households,b+1|]
		present = selectindex((arows :> 0) :& (brows :> 0))
		arows = arows[present]
		brows = brows[present]
		aday = maps[|1,a+1 \ days,a+1|]
		bday = maps[|1,b+1 \ days,b+1|]
		present = selectindex((aday :> 0) :& (bday :> 0))
		aday = aday[present]
		bday = bday[present]
		dates = maps[present,1]
		x = J(expected, 1, .)
		ever = J(rows(arows), 1, 0)
		matched = J(rows(dates), 1, 0)
		last = dry = zero = checked = 0
		block = 128
		for (j = 1; j <= rows(dates); j = j + block) {
			stop = min((j+block-1, rows(dates)))
			ra = p[a].rain[arows, aday[|j \ stop|]]
			rb = p[b].rain[brows, bday[|j \ stop|]]
			d = ra - rb
			counts = (rows(d) :- colmissing(d))'
			matched[|j \ stop|] = counts :> 0
			n = sum(counts)
			if (!n) continue
			ever = ever :| (rowmissing(d) :< cols(d))
			flat = vec(d)
			valid = select(flat, flat :< .)
			assert(rows(valid) == n)
			x[|last+1 \ last+n|] = valid
			zero = zero + sum(valid :== 0)
			dry = dry + sum(vec((ra :== 0) :& (rb :== 0)))
			if (!checked) {
				// Check independent reverse subtraction and agreement on sourced cells.
				sample = selectindex(flat :< .)
				sample = sample[|1 \ min((n, 20))|]
				flat = vec(rb) - vec(ra)
				assert(all(valid[|1 \ rows(sample)|] :== -flat[sample]))
				flat = vec(ra :== rb)
				assert(all((valid[|1 \ rows(sample)|] :== 0) :== flat[sample]))
				checked = rows(sample)
			}
			last = last + n
		}
		assert(last == expected)
		assert(abs(quadcolsum(x)-maps[days+households+pair,2]) <=
			1e-8 * max((1, abs(quadcolsum(x)))))
		assert(dry <= zero)

		// Count exact zeros separately and index the remaining values by interval.
		nonzero = select(x, x :!= 0)
		assert(rows(nonzero) + zero == last)
		first_bucket = floor(min(x)/step)
		last_bucket = floor(max(x)/step)
		dates = select(dates, matched)
		avg_signed = quadcolsum(x)/last
		avg_absolute = quadcolsum(abs(x))/last
		tails = (sum(x :< -limit) + sum(x :> limit))/last
		x = J(0, 1, .)
		interval = floor(nonzero :/ step)
		buckets = sum_diff_buckets(nonzero, interval, step, first_bucket, last_bucket, zero)
		cumulative = runningsum(buckets[.,1])
		assert(cumulative[rows(cumulative)] == last)
		quantiles = J(1, 5, .)
		for (j = 1; j <= 5; j++) {
			quantiles[j] = sum_diff_quantile(nonzero, interval, cumulative, first_bucket,
				zero, last, (.5, .05, .25, .75, .95)[j])
		}
		varies = avg_absolute > 0 & (zero > 0 | min(nonzero) != max(nonzero))
		st_matrix(audit, (last, sum(ever), rows(dates), dates[1], dates[rows(dates)],
			avg_signed, quantiles[1], avg_absolute, quantiles[|2 \ 5|],
			zero/last, dry/last, (zero-dry)/last, tails, varies))
		if (!varies) return

		weights = sum_diff_weights(buckets, first_bucket, step, ceil((limit+2*h)/step)+2)
		exact = J(5, 3, .)
		for (j = 1; j <= 5; j++) {
			point = (-5, -1, 0, 1, 5)[j]
			window = select(nonzero, abs(nonzero :- point) :< 2*h)
			window = abs(window :- point)
			for (i = 1; i <= 3; i++) {
				width = h * (.5, 1, 2)[i]
				exact[j,i] = (sum(1 :- select(window, window :< width) :/ width) +
					zero * max((0, 1-abs(point)/width))) / (last*width)
			}
		}
		st_matrix(benchmark, exact)
	}

	end


************************************************************************
**# 2 - load the available wave 1 daily files
************************************************************************

* retain only aggregate summaries and process one country at a time
	postfile		`summary' str16 country byte product_a product_b ///
			long pairs long households long dates int first_date int last_date ///
			double mean_signed double median_signed double mean_absolute ///
			double p05 double p25 double p75 double p95 ///
			double exact_zero double both_dry double other_exact double outside_display ///
			long common_pairs long common_households long common_dates ///
			int common_first int common_last double bandwidth using "`stats'", replace
	local			processed 0
	foreach country of local countries {
		local		daily "`root'/`country'/wave_1/daily"
		capture local	folders : dir "`daily'" dirs "*"
		if _rc | `"`folders'"' == "" {
			display		as text "`country': no wave 1 survey directory"
			continue
		}

	* use the verified inverse rename for the Malawi and Tanzania seasonal files
		local		seasonal = inlist("`country'", "malawi", "tanzania")
		local		found 0
		mata: rainfall = sum_diff_product(1, 6)
		forvalues j = 1/6 {
			local		product : word `j' of `products'
			local		suffix : word `j' of `suffixes'
			local		input ""
			foreach folder of local folders {
				local		files : dir "`daily'/`folder'" files "*_`suffix'_daily.dta"
				foreach file of local files {
					if "`input'" != "" {
						display		as error "`country' `product': multiple daily extracts"
						exit 459
					}
					local		input "`daily'/`folder'/`file'"
				}
			}
			if "`input'" == "" {
				display		as text "`country' `product': missing wave 1 extract"
				mata: rainfall[`j'] = sum_diff_empty()
				continue
			}
			display		as text "`country' `product': `input'"
			quietly use	"`input'", clear
			unab		variables : _all
			local		id : word 1 of `variables'
			if !inlist("`id'", "household_id", "case_id", "hhid", "uid", "hh_id", "hid") {
				display		as error "unrecognized household identifier: `id'"
				exit 459
			}
			sort		`id', stable
			mata: rainfall[`j'] = sum_diff_read("`id'", `seasonal', "`source'")
			matrix colnames `source' = households dates first last missing negative ///
					zero minimum maximum duplicates above_1000
			matrix list	`source', format(%12.4g)
			local		++found
		}
		if !`found' continue

************************************************************************
**## 2.1 - audit pairwise and common coverage
************************************************************************

		clear
		mata: weights = J(0, 2, .)
		mata: maps = sum_diff_coverage(rainfall, "`support'")
		matrix colnames `support' = union_hh union_days union_first union_last ///
				common_n common_hh common_days common_first common_last bandwidth
		matrix list	`support', format(%12.4g)
		local		hh = `support'[1,1]
		local		days = `support'[1,2]
		local		h = `support'[1,10]
		local		h_label : display %4.2f `h'
		local		charts ""
		graph drop	_all

************************************************************************
**# 3 - pair summaries and triangular kernel densities
************************************************************************

		forvalues b = 2/6 {
			forvalues a = 1/`=`b'-1' {
				local		product_a : word `a' of `products'
				local		product_b : word `b' of `products'
				local		title "`product_a' - `product_b'"
				mata: sum_diff_pair(rainfall, maps, `days', `hh', `a', `b', `h', ///
						`limit', `step', "`result'", "`bench'", weights)
				local		n = `result'[1,1]
				local		agreement : display %5.1f (100 * `result'[1,13])
				local		tails : display %5.2f (100 * `result'[1,16])
				local		entries ""
				forvalues j = 1/16 {
					local		entries "`entries' (`result'[1,`j'])"
				}
				post		`summary' ("`country'") (`a') (`b') `entries' ///
						(`support'[1,5]) (`support'[1,6]) (`support'[1,7]) ///
						(`support'[1,8]) (`support'[1,9]) (`h')
				local		charts "`charts' pair_`a'_`b'"
				local		panelopts title("`title'", size(medsmall)) ///
						xline(0, lcolor(gs8) lpattern(dash)) ///
						xscale(range(-`limit' `limit')) xlabel(-25(25)25, labsize(small)) ///
						xtitle("") ytitle("") ylabel(, nogrid labsize(small)) ///
						legend(off) name(pair_`a'_`b', replace) nodraw
				clear
				if !`n' | `result'[1,17] == 0 {
					local		status "No matched household-days"
					if `n' & `result'[1,13] == 1 local status "All differences zero"
					if `n' & `result'[1,13] < 1 local status "Constant difference"
					set obs		2
					generate	x = cond(_n == 1, -`limit', `limit')
					generate	y = 0
					twoway		scatter y x, msymbol(none) `panelopts' ///
							subtitle("`status'", size(small)) ylabel(none)
					continue
				}

			* compute the full-support KDE on a common display grid at h/2, h and 2h
				local		grid_n = 2*round(`limit'/`step') + 1
				quietly set obs	`=2*ceil((`limit'+2*`h')/`step')+5'
				generate	double grid = (_n - 1)*`step' - `limit' in 1/`grid_n'
				generate	double node = .
				generate	double weight = .
				mata: st_store((1::rows(weights)), ("node","weight"), weights)
				local		col 0
				display		as text "`country' `title': N=" %12.0fc `n' ///
						", zero=" %6.2f (100*`result'[1,13]) "%, outside ±`limit'=" ///
						%6.2f (100*`result'[1,16]) "%"
				foreach multiple in .5 1 2 {
					local		++col
					quietly kdensity node if weight > 0 [aw=weight], ///
							kernel(triangle) bwidth(`=`h'*`multiple'') ///
							at(grid) generate(density) nograph
					forvalues check = 1/5 {
						local		point : word `check' of -5 -1 0 1 5
						local		i = round((`point'+`limit')/`step') + 1
						if abs(density[`i'] - `bench'[`check',`col']) >= .000002 {
							display		as error "density audit at " `point' ", bandwidth " ///
									(`h'*`multiple') ", Stata " density[`i'] ///
									", direct " `bench'[`check',`col']
						}
						assert		abs(density[`i'] - `bench'[`check',`col']) < .000002
					}
					quietly summarize density if !missing(grid), meanonly
					display		as text "  bandwidth " %5.2f (`h'*`multiple') ///
							", peak " %8.4f r(max) ", density at zero " ///
							%8.4f density[`=round(`limit'/`step')+1']
					if `multiple' == 1 rename density main_density
					else drop	density
				}
				twoway		line main_density grid, lcolor(navy) lwidth(medthin) ///
						subtitle("Exact zero `agreement'%  |  Outside `tails'%", size(small)) ///
						`panelopts'
			}
		}

	* reserve the upper triangle and diagonal and label each subtraction explicitly
		graph combine	`charts', cols(6) ///
				holes(1/6 8/12 15/18 22/24 29/30 36) xcommon ycommon ///
				title("`=strproper("`country'")': daily rainfall disagreement") ///
				subtitle("Wave 1 household-days  |  Triangular kernel, bandwidth `h_label' mm/day") ///
				b1title("Signed difference (mm/day)", size(small)) ///
				l1title("Density", size(small)) ///
				note("Display: -`limit' to +`limit' mm/day. Densities use full matched support." ///
				"Exact zeros include days when both products report dry. See summary for the breakdown.", size(vsmall)) ///
				xsize(15) ysize(12) imargin(tiny) name(sum_diff, replace)
		graph export	"$figures/`country'_sum_diff.png", width(3000) replace
		confirm file	"$figures/`country'_sum_diff.png"
		local		++processed
	}

************************************************************************
**# 4 - verify and save country-pair summaries
************************************************************************

* verify coverage and agreement identities before saving the aggregate results
	postclose		`summary'
	if !`processed' exit 2000
	use				"`stats'", clear
	isid			country product_a product_b
	bysort			country: assert _N == 15
	assert			_N == 15 * `processed'
	assert			inrange(product_a, 1, 5) & inrange(product_b, product_a+1, 6)
	assert			pairs >= common_pairs
	assert			abs(exact_zero - both_dry - other_exact) < 1e-12 if pairs
	assert			inrange(outside_display, 0, 1) if pairs
	label define	rainfall_product 1 "ARC2" 2 "CHIRPS" 3 "CPC" 4 "ERA5" ///
			5 "MERRA-2" 6 "TAMSAT", replace
	label values	product_a product_b rainfall_product
	format			first_date last_date common_first common_last %tdCCYY-NN-DD
	label variable	mean_signed "mean of product_a minus product_b (mm/day)"
	label variable	outside_display "share of signed differences outside [-25, 25] mm/day"
	label variable	common_pairs "household-days observed in all six products"
	label data		"Wave 1 daily rainfall disagreement by country and pair"
	quietly compress
	save			"$export/sum_diff_summary.dta", replace
	display			as result "verified `processed' countries and " _N " pair summaries"
	log close

/* END */
