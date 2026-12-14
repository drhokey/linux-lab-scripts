pipeline {
    agent any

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
                    image 'fedora:latest'
                    args '-u root'
                }
            }
            steps {
                sh '''
                    set -e
                    dnf install -y rpm-build rpmdevtools
                    rpmdev-setuptree
                    mkdir -p ~/rpmbuild/SOURCES/${PACKAGE_NAME}-${PACKAGE_VERSION}
                    cp count_files.sh count-files.conf count_files.1 ~/rpmbuild/SOURCES/${PACKAGE_NAME}-${PACKAGE_VERSION}/
                    (cd ~/rpmbuild/SOURCES && tar czvf ${PACKAGE_NAME}-${PACKAGE_VERSION}.tar.gz ${PACKAGE_NAME}-${PACKAGE_VERSION})
                    cp ${WORKSPACE}/packaging/rpm/count-files.spec ~/rpmbuild/SPECS/
                    rpmbuild -ba ~/rpmbuild/SPECS/count-files.spec
                    rm -rf ${WORKSPACE}/out/rpm
                    mkdir -p ${WORKSPACE}/out/rpm
                    cp ~/rpmbuild/RPMS/noarch/*.rpm ${WORKSPACE}/out/rpm/
                    ls -la ${WORKSPACE}/out/rpm/*.rpm
                '''
                stash includes: 'out/rpm/*.rpm', name: 'rpm-pkg'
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
                sh '''
                    set -e
                    export DEBIAN_FRONTEND=noninteractive
                    apt-get update
                    apt-get install -y build-essential debhelper devscripts
                    rm -rf ${WORKSPACE}/build-deb ${WORKSPACE}/out/deb
                    mkdir -p ${WORKSPACE}/build-deb/${PACKAGE_NAME}-${PACKAGE_VERSION} ${WORKSPACE}/out/deb
                    cp count_files.sh count-files.conf count_files.1 ${WORKSPACE}/build-deb/${PACKAGE_NAME}-${PACKAGE_VERSION}/
                    cp -r packaging/deb/debian ${WORKSPACE}/build-deb/${PACKAGE_NAME}-${PACKAGE_VERSION}/
                    (cd ${WORKSPACE}/build-deb/${PACKAGE_NAME}-${PACKAGE_VERSION} && dpkg-buildpackage -us -uc -b)
                    cp ${WORKSPACE}/build-deb/*.deb ${WORKSPACE}/out/deb/
                    ls -la ${WORKSPACE}/out/deb/*.deb
                '''
                stash includes: 'out/deb/*.deb', name: 'deb-pkg'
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
                sh 'rm -rf ${WORKSPACE}/out/rpm'
                unstash 'rpm-pkg'
                sh '''
                    set -e
                    rpm -ivh out/rpm/${PACKAGE_NAME}-*.rpm
                    count_files
                    rpm -e ${PACKAGE_NAME}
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
                sh 'rm -rf ${WORKSPACE}/out/deb'
                unstash 'deb-pkg'
                sh '''
                    set -e
                    export DEBIAN_FRONTEND=noninteractive
                    dpkg -i out/deb/${PACKAGE_NAME}_*.deb || apt-get install -f -y
                    count_files
                    apt-get remove -y ${PACKAGE_NAME}
                '''
            }
        }
    }

    post {
        success {
            archiveArtifacts artifacts: 'out/rpm/*.rpm, out/deb/*.deb', allowEmptyArchive: true
            echo 'Build completed successfully!'
        }
        failure {
            echo 'Build failed!'
        }
        always {
            deleteDir()
        }
    }
}
