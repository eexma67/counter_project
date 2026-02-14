pipeline {
    agent any

    parameters {
        choice(name: 'SIM_TOOL', choices: ['xsim', 'questa'], description: 'Simulation tool')
        choice(name: 'BUILD_TYPE', choices: ['full', 'sim_only', 'hw_only'], description: 'Pipeline scope')
        string(name: 'WIDTH', defaultValue: '8', description: 'Counter bit width')
        booleanParam(name: 'RUN_HIL', defaultValue: true, description: 'Run hardware-in-the-loop tests')
        string(name: 'KR260_TARGET', defaultValue: '192.168.0.58', description: 'KR260 board IP')
    }

    environment {
        VIVADO_HOME     = '/opt/Xilinx/Vivado/2024.1'
        PART            = 'xck26-sfvc784-2LV-c'
        PROJECT_NAME    = 'counter_8bit'
        WORK_DIR        = "${WORKSPACE}/build"
        SIM_DIR         = "${WORKSPACE}/sim"
        RESULTS_DIR     = "${WORKSPACE}/results"
        WIDTH           = "${params.WIDTH}"
    }

    options {
        timestamps()
        timeout(time: 1, unit: 'HOURS')
        buildDiscarder(logRotator(numToKeepStr: '20'))
    }

    stages {
        stage('Checkout & Setup') {
            steps {
                checkout scm
                sh '''
                    echo "=== Environment ==="
                    source ${VIVADO_HOME}/settings64.sh
                    vivado -version
                    echo "Counter WIDTH: ${WIDTH}"
                    echo "Target Part:   ${PART}"
                    mkdir -p ${WORK_DIR} ${SIM_DIR} ${RESULTS_DIR}
                '''
            }
        }

        stage('RTL Lint') {
            steps {
                sh '''
                    echo "=== Verilator Lint ==="
                    verilator --lint-only -Wall -Wno-fatal \
                        -DWIDTH=${WIDTH} \
                        rtl/counter_8bit.sv \
                        --top-module counter_8bit \
                        2>&1 | tee ${RESULTS_DIR}/lint_report.log || true
                '''
            }
            post {
                always {
                    archiveArtifacts artifacts: 'results/lint_report.log', allowEmptyArchive: true
                }
            }
        }

        stage('UVM Simulation') {
            when {
                expression { return params.BUILD_TYPE != 'hw_only' }
            }
            stages {
                stage('Compile UVM TB') {
                    steps {
                        sh '''
                            source ${VIVADO_HOME}/settings64.sh
                            cd ${SIM_DIR}

                            echo "=== Compiling RTL + UVM Testbench ==="
                            xvlog -sv \
                                -d WIDTH=${WIDTH} \
                                -L uvm \
                                ${WORKSPACE}/rtl/counter_8bit.sv \
                                ${WORKSPACE}/tb/uvm/counter_if.sv \
                                ${WORKSPACE}/tb/uvm/env/counter_env_pkg.sv \
                                ${WORKSPACE}/tb/uvm/sequences/counter_sequences.sv \
                                ${WORKSPACE}/tb/uvm/tests/counter_tests.sv \
                                ${WORKSPACE}/tb/uvm/tb_top.sv \
                                --log compile.log 2>&1
                        '''
                    }
                }
                stage('Elaborate') {
                    steps {
                        sh '''
                            source ${VIVADO_HOME}/settings64.sh
                            cd ${SIM_DIR}

                            xelab tb_top -relax -s sim_snapshot \
                                -L uvm \
                                -timescale 1ns/1ps \
                                --log elaborate.log 2>&1
                        '''
                    }
                }
                stage('Run UVM Tests') {
                    steps {
                        sh '''
                            source ${VIVADO_HOME}/settings64.sh
                            cd ${SIM_DIR}

                            # Truncate summary to avoid stale results from prior builds
                            > ${RESULTS_DIR}/test_summary.txt

                            for TEST in \
                                counter_count_up_test \
                                counter_count_down_test \
                                counter_load_test \
                                counter_saturate_up_test \
                                counter_saturate_down_test \
                                counter_enable_toggle_test \
                                counter_random_test; do

                                echo "=== Running: ${TEST} ==="
                                xsim sim_snapshot \
                                    -testplusarg "UVM_TESTNAME=${TEST}" \
                                    -testplusarg "UVM_VERBOSITY=UVM_MEDIUM" \
                                    --log ${RESULTS_DIR}/${TEST}.log \
                                    -runall \
                                    2>&1 || true

                                # Determine pass/fail from log
                                if grep -q "TEST PASSED" ${RESULTS_DIR}/${TEST}.log 2>/dev/null; then
                                    echo "PASS: ${TEST}" >> ${RESULTS_DIR}/test_summary.txt
                                else
                                    echo "FAIL: ${TEST}" >> ${RESULTS_DIR}/test_summary.txt
                                fi
                            done

                            echo "=== Test Summary ==="
                            cat ${RESULTS_DIR}/test_summary.txt
                        '''
                    }
                }
            }
            post {
                always {
                    archiveArtifacts artifacts: 'results/**/*.log', allowEmptyArchive: true
                    sh '''
                        python3 ${WORKSPACE}/scripts/uvm_log_to_junit.py \
                            ${RESULTS_DIR}/test_summary.txt \
                            ${RESULTS_DIR}/uvm_results.xml || true
                    '''
                    junit allowEmptyResults: true, testResults: 'results/uvm_results.xml'
                }
            }
        }

        stage('Synthesis') {
            when {
                expression { return params.BUILD_TYPE != 'sim_only' }
            }
            steps {
                sh '''
                    source ${VIVADO_HOME}/settings64.sh
                    cd ${WORK_DIR}

                    echo "=== Running Vivado Synthesis ==="
                    vivado -mode batch \
                        -source ${WORKSPACE}/scripts/build_counter.tcl \
                        -tclargs \
                            ${PART} \
                            ${WORKSPACE}/rtl \
                            ${WORKSPACE}/constraints \
                            ${WIDTH} \
                        -log ${RESULTS_DIR}/vivado_synth.log \
                        -journal ${RESULTS_DIR}/vivado_synth.jou

                    # Copy reports
                    cp -f utilization.rpt timing_summary.rpt ${RESULTS_DIR}/ 2>/dev/null || true
                '''
            }
            post {
                always {
                    archiveArtifacts artifacts: 'results/vivado_synth.log', allowEmptyArchive: true
                    archiveArtifacts artifacts: 'results/utilization.rpt', allowEmptyArchive: true
                    archiveArtifacts artifacts: 'results/timing_summary.rpt', allowEmptyArchive: true
                }
            }
        }

        stage('Hardware-in-the-Loop') {
            when {
                allOf {
                    expression { return params.RUN_HIL == true }
                    expression { return params.BUILD_TYPE != 'sim_only' }
                }
            }
            steps {
                sh '''
                    echo "=== Hardware-in-the-Loop Tests ==="
                    python3 ${WORKSPACE}/scripts/hil_test_runner.py \
                        --target ${KR260_TARGET} \
                        --user ubuntu \
                        --output-dir ${RESULTS_DIR}/hil \
                        --tests all \
                        2>&1 | tee ${RESULTS_DIR}/hil_test.log || true
                '''
            }
            post {
                always {
                    archiveArtifacts artifacts: 'results/hil/**', allowEmptyArchive: true
                }
            }
        }
    }

    post {
        success {
            echo 'Pipeline PASSED — All stages completed successfully'
        }
        failure {
            echo 'Pipeline FAILED'
        }
        always {
            archiveArtifacts artifacts: 'results/**', allowEmptyArchive: true
        }
    }
}
