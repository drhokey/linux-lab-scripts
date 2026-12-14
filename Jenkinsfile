
pipeline {
    agent any

    options {
        skipDefaultCheckout(true)
        disableConcurrentBuilds()
    }

    environment {
        PACKAGE_NAME = 'count-files'
        PACKAGE_VERSION = '2.0'
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
                sh 'ls -la'
            }
        }

        stage('Test Script') {
            steps {
                sh '''
                    set -e
                    chmod +x count_files.sh
                    bash -n count_files.sh
                    ./count_files.sh
                '''
            }
        }

        stage('Build RPM') {
            agent {
                docker {
                    image 'oraclelinux:8'
                    args '-u root'
                }
            }

            steps {
                checkout scm

                sh '''
                    set -e

                    rm -f "${WORKSPACE}"/*.rpm

                    dnf install -y rpm-build rpmdevtools tar gzip

                    rpmdev-setuptree

                    mkdir -p ~/rpmbuild/SOURCES/${PACKAGE_NAME}-${PACKAGE_VERSION}

                    cp count_files.sh count-files.conf count_files.1 \
                        ~/rpmbuild/SOURCES/${PACKAGE_NAME}-${PACKAGE_VERSION}/

                    cd ~/rpmbuild/SOURCES

                    tar czvf ${PACKAGE_NAME}-${PACKAGE_VERSION}.tar.gz \
                        ${PACKAGE_NAME}-${PACKAGE_VERSION}

                    cp "${WORKSPACE}/packaging/rpm/count-files.spec" \
                        ~/rpmbuild/SPECS/

                    rpmbuild -ba ~/rpmbuild/SPECS/count-files.spec

                    cp ~/rpmbuild/RPMS/noarch/*.rpm "${WORKSPACE}/"

                    chown 1000:1000 "${WORKSPACE}"/*.rpm
                    chmod 644 "${WORKSPACE}"/*.rpm

                    ls -lh "${WORKSPACE}"/*.rpm
                '''

                stash includes: '*.rpm', name: 'rpm-pkg'
            }
        }

        stage('Build DEB') {
            agent {
                docker {
                    image 'ubuntu:latest'
                    args '-u root'
                }
            }

            steps {
                checkout scm

                sh '''
                    set -e

                    export DEBIAN_FRONTEND=noninteractive

                    rm -rf build
                    rm -f "${WORKSPACE}"/*.deb

                    apt-get update
                    apt-get install -y build-essential debhelper devscripts

                    mkdir -p build/${PACKAGE_NAME}-${PACKAGE_VERSION}

                    cp count_files.sh count-files.conf count_files.1 \
                        build/${PACKAGE_NAME}-${PACKAGE_VERSION}/

                    cp -r packaging/deb/debian \
                        build/${PACKAGE_NAME}-${PACKAGE_VERSION}/

                    cd build/${PACKAGE_NAME}-${PACKAGE_VERSION}

                    dpkg-buildpackage -us -uc -b

                    cp ../*.deb "${WORKSPACE}/"

                    cd "${WORKSPACE}"

                    chown 1000:1000 "${WORKSPACE}"/*.deb
                    chmod 644 "${WORKSPACE}"/*.deb

                    chown -R 1000:1000 build

                    ls -lh "${WORKSPACE}"/*.deb
                '''

                stash includes: '*.deb', name: 'deb-pkg'
            }
        }

        stage('Test RPM Installation') {
            agent {
                docker {
                    image 'oraclelinux:8'
                    args '-u root'
                }
            }

            steps {
                sh 'rm -f ./*.rpm'

                unstash 'rpm-pkg'

                sh '''
                    set -e

                    ls -lh *.rpm

                    rpm -ivh ${PACKAGE_NAME}-*.rpm

                    rpm -q ${PACKAGE_NAME}

                    count_files

                    rpm -e ${PACKAGE_NAME}

                    echo "RPM installation test passed"
                '''
            }
        }

        stage('Test DEB Installation') {
            agent {
                docker {
                    image 'ubuntu:latest'
                    args '-u root'
                }
            }

            steps {
                sh 'rm -f ./*.deb'

                unstash 'deb-pkg'

                sh '''
                    set -e

                    export DEBIAN_FRONTEND=noninteractive

                    ls -lh *.deb

                    apt-get update

                    apt-get install -y ./${PACKAGE_NAME}_*.deb

                    dpkg -s ${PACKAGE_NAME}

                    count_files

                    apt-get remove -y ${PACKAGE_NAME}

                    echo "DEB installation test passed"
                '''
            }
        }
    }

    post {
        success {
            unstash 'rpm-pkg'
            unstash 'deb-pkg'

            archiveArtifacts artifacts: '*.rpm, *.deb',
                             fingerprint: true,
                             allowEmptyArchive: false

            echo 'Build completed successfully!'
        }

        failure {
            echo 'Build failed!'
        }

        cleanup {
            deleteDir()
        }
    }
}
