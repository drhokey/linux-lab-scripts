pipeline {
    agent any
    options {
        skipDefaultCheckout(true)
        disableConcurrentBuilds()
    }
    parameters {
        string(name: 'RELEASE_VERSION', defaultValue: '2.1', description: 'Package version')
        booleanParam(name: 'PUBLISH_RELEASE', defaultValue: false, description: 'Publish to GitHub Releases')
        string(name: 'NOTIFY_EMAIL', defaultValue: '', description: 'Notification email')
    }
    environment {
        PACKAGE_NAME = 'count-files'
        PACKAGE_VERSION = "${params.RELEASE_VERSION}"
        GITHUB_REPO = 'drhokey/linux-lab-scripts'
    }
    stages {
        stage('Checkout') {
            steps {
                deleteDir()
                checkout scm
                script {
                    if (!(params.RELEASE_VERSION ==~ /[0-9]+[.][0-9]+([.][0-9]+)?/)) {
                        error('Invalid package version')
                    }
                    env.SOURCE_COMMIT = sh(script: 'git rev-parse HEAD', returnStdout: true).trim()
                }
                stash name: 'source-code', includes: '**/*', excludes: '.git/**'
            }
        }
        stage('Test Script') {
            steps {
                sh 'chmod +x count_files.sh && bash -n count_files.sh && ./count_files.sh'
            }
        }
        // Task 1: Static analysis
        stage('Static Analysis') {
            agent { docker { image 'koalaman/shellcheck-alpine:stable'; args '-u root --entrypoint=""' } }
            steps {
                dir('shellcheck-work') {
                    deleteDir()
                    unstash 'source-code'
                    sh 'shellcheck --version && shellcheck -S warning count_files.sh'
                }
            }
        }
        // Tasks 2 and 5: Parallel builds and versioning
        stage('Build Packages') {
            parallel {
                stage('Build RPM') {
                    agent { docker { image 'oraclelinux:8'; args '-u root' } }
                    steps {
                        dir('rpm-work') {
                            deleteDir()
                            unstash 'source-code'
                            sh '''
                                set -e
                                dnf install -y rpm-build tar gzip
                                TOPDIR=/tmp/rpmbuild
                                mkdir -p "$TOPDIR/BUILD" "$TOPDIR/BUILDROOT" "$TOPDIR/RPMS" "$TOPDIR/SOURCES" "$TOPDIR/SPECS" "$TOPDIR/SRPMS"
                                SRC="$TOPDIR/SOURCES/${PACKAGE_NAME}-${PACKAGE_VERSION}"
                                mkdir -p "$SRC"
                                cp count_files.sh count-files.conf count_files.1 "$SRC/"
                                tar -czf "$SRC.tar.gz" -C "$TOPDIR/SOURCES" "${PACKAGE_NAME}-${PACKAGE_VERSION}"
                                cp packaging/rpm/count-files.spec "$TOPDIR/SPECS/"
                                sed -i -E "s/^Version:.*/Version: ${PACKAGE_VERSION}/" "$TOPDIR/SPECS/count-files.spec"
                                rpmbuild --define "_topdir $TOPDIR" -ba "$TOPDIR/SPECS/count-files.spec"
                                cp "$TOPDIR"/RPMS/noarch/*.rpm .
                                chown 1000:1000 ./*.rpm
                                chmod 644 ./*.rpm
                                ls -lh *.rpm
                            '''
                            stash name: 'rpm-pkg', includes: '*.rpm'
                        }
                    }
                }
                stage('Build DEB') {
                    agent { docker { image 'ubuntu:latest'; args '-u root' } }
                    steps {
                        dir('deb-work') {
                            deleteDir()
                            unstash 'source-code'
                            sh '''
                                set -e
                                export DEBIAN_FRONTEND=noninteractive
                                apt-get update
                                apt-get install -y build-essential debhelper devscripts
                                BUILD_DIR="/tmp/${PACKAGE_NAME}-${PACKAGE_VERSION}"
                                mkdir -p "$BUILD_DIR"
                                cp count_files.sh count-files.conf count_files.1 "$BUILD_DIR/"
                                cp -r packaging/deb/debian "$BUILD_DIR/"
                                DEST="$PWD"
                                cd "$BUILD_DIR"
                                sed -i -E "1s/[(][^)]*[)]/(${PACKAGE_VERSION}-1)/" debian/changelog
                                dpkg-buildpackage -us -uc -b
                                cp ../${PACKAGE_NAME}_*.deb "$DEST/"
                                cd "$DEST"
                                chown 1000:1000 ./*.deb
                                chmod 644 ./*.deb
                                ls -lh *.deb
                            '''
                            stash name: 'deb-pkg', includes: '*.deb'
                        }
                    }
                }
            }
        }
        stage('Test RPM Installation') {
            agent { docker { image 'oraclelinux:8'; args '-u root' } }
            steps {
                dir('rpm-test') {
                    deleteDir()
                    unstash 'rpm-pkg'
                    sh '''
                        set -e
                        rpm -ivh ${PACKAGE_NAME}-*.rpm
                        rpm -q "$PACKAGE_NAME"
                        count_files
                        rpm -e "$PACKAGE_NAME"
                    '''
                }
            }
        }
        stage('Test DEB Installation') {
            agent { docker { image 'ubuntu:latest'; args '-u root' } }
            steps {
                dir('deb-test') {
                    deleteDir()
                    unstash 'deb-pkg'
                    sh '''
                        set -e
                        export DEBIAN_FRONTEND=noninteractive
                        apt-get update
                        apt-get install -y ./${PACKAGE_NAME}_*.deb
                        dpkg -s "$PACKAGE_NAME"
                        count_files
                        apt-get remove -y "$PACKAGE_NAME"
                    '''
                }
            }
        }
        stage('Archive Packages') {
            steps {
                dir('artifacts') {
                    deleteDir()
                    unstash 'rpm-pkg'
                    unstash 'deb-pkg'
                    archiveArtifacts artifacts: '*.rpm, *.deb', fingerprint: true, allowEmptyArchive: false
                }
            }
        }
        // Tasks 4 and 5: Publication and Git tagging
        stage('Publish Packages') {
            when { beforeAgent true; expression { params.PUBLISH_RELEASE } }
            agent { docker { image 'alpine:latest'; args '-u root' } }
            steps {
                dir('release-work') {
                    deleteDir()
                    unstash 'rpm-pkg'
                    unstash 'deb-pkg'
                    sh 'apk add --no-cache github-cli git'
                    withCredentials([string(credentialsId: 'github-release-token', variable: 'GH_TOKEN')]) {
                        sh '''
                            set +x
                            set -e
                            TAG="v${PACKAGE_VERSION}"
                            if git ls-remote --exit-code --tags "https://github.com/${GITHUB_REPO}.git" "refs/tags/$TAG" >/dev/null; then
                                echo "Tag $TAG already exists; choose a new version"
                                exit 1
                            fi
                            gh release create "$TAG" ./*.rpm ./*.deb --repo "$GITHUB_REPO" --target "$SOURCE_COMMIT" --title "count-files ${PACKAGE_VERSION}" --notes "Built and tested by Jenkins build ${BUILD_NUMBER}"
                        '''
                    }
                }
            }
        }
    }
    // Task 3: Email notification
    post {
        success { echo 'Build completed successfully!' }
        failure { echo 'Build failed!' }
        always {
            script {
                if (params.NOTIFY_EMAIL?.trim()) {
                    emailext to: params.NOTIFY_EMAIL,
                        subject: "${currentBuild.currentResult}: ${env.JOB_NAME} #${env.BUILD_NUMBER}",
                        body: "Version: ${env.PACKAGE_VERSION}\nResult: ${currentBuild.currentResult}\nDetails: ${env.BUILD_URL}"
                }
            }
        }
        cleanup { deleteDir() }
    }
}
