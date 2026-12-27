#!/bin/sh

# Goal of this test:
# - ensure that spiped and spipe reject connection timeouts (-o) which
#   cannot be represented in a struct timeval: non-finite values and values
#   larger than the maximum timer duration.
# - ensure that spiped accepts the maximum timer duration.

### Constants
c_valgrind_min=1

### Helper: check that a command exits 1 with an '-o' parse error.
check_parse_error() {
	_check_parse_error_desc=$1
	shift
	setup_check "${_check_parse_error_desc}"
	_check_parse_error_err="${s_basename}-${c_count_next}.err"
	"$@" < /dev/null 2> "${_check_parse_error_err}" &
	_check_parse_error_pid=$!
	"${msleep}" 1000
	if kill -0 "${_check_parse_error_pid}" 2>/dev/null; then
		# The command is still running: it accepted its arguments.
		kill "${_check_parse_error_pid}"
		wait "${_check_parse_error_pid}" 2>/dev/null || :
		echo 1 > "${c_exitfile}"
	else
		wait "${_check_parse_error_pid}"
		_check_parse_error_rc=$?
		if [ "${_check_parse_error_rc}" -eq 1 ] &&	\
		    grep -q "Error parsing argument: -o " "${_check_parse_error_err}"; then
			echo 0 > "${c_exitfile}"
		else
			echo 1 > "${c_exitfile}"
		fi
	fi
}

### Actual command
scenario_cmd() {
	# spiped rejects non-finite and too-large -o values.
	check_parse_error "spiped rejects -o inf" \
	    ${c_valgrind_cmd} "${spiped_binary}" -e \
	    -s "${src_sock}" -t "${mid_sock}" -k /dev/null -F -o inf
	check_parse_error "spiped rejects -o 1e308" \
	    ${c_valgrind_cmd} "${spiped_binary}" -e \
	    -s "${src_sock}" -t "${mid_sock}" -k /dev/null -F -o 1e308

	# spipe rejects non-finite and too-large -o values.
	check_parse_error "spipe rejects -o inf" \
	    ${c_valgrind_cmd} "${spipe_binary}" -t "${mid_sock}" \
	    -k /dev/null -o inf
	check_parse_error "spipe rejects -o 1e308" \
	    ${c_valgrind_cmd} "${spipe_binary}" -t "${mid_sock}" \
	    -k /dev/null -o 1e308

	# spiped still accepts the largest allowed -o value.
	setup_check "spiped accepts -o 1e9"
	${c_valgrind_cmd} "${spiped_binary}" -e			\
	    -s "${src_sock}" -t "${mid_sock}" -k /dev/null -F -o 1e9 \
	    2> "${s_basename}-max.err" &
	spiped_pid=$!
	"${msleep}" 500
	if kill -0 "${spiped_pid}" 2>/dev/null; then
		echo 0 > "${c_exitfile}"
		kill "${spiped_pid}"
	else
		echo 1 > "${c_exitfile}"
	fi
	wait "${spiped_pid}" 2>/dev/null || :
}
