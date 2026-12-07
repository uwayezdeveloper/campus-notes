// Jenkinsfile: declarative CI pipeline for the campus-notes web application (Activity 13)
pipeline {
  // Default agent: any Jenkins agent that has the Docker CLI
  agent any

  options {
    // Abort a hung build after 20 minutes
    timeout(time: 20, unit: 'MINUTES')
    // Never run two builds of this job at the same time
    disableConcurrentBuilds()
    // Keep only the last 20 builds
    buildDiscarder(logRotator(numToKeepStr: '20'))
  }

  // Jenkins is on a private network GitHub webhooks cannot reach: poll Git every ~2 minutes
  triggers { pollSCM('H/2 * * * *') }

  environment {
    // Local, lab-only image tag for this build (never pushed)
    IMAGE  = "campus-notes:ci-${env.BUILD_NUMBER}"
    // Private, internal-only Docker network for this build
    CI_NET = "cn-ci-${env.BUILD_NUMBER}"
    // Name of the campus-notes container started on that network
    APP    = "cn-app-${env.BUILD_NUMBER}"
  }

  stages {
    stage('Checkout') {
      steps {
        // Fetch the commit that triggered this build
        checkout scm
        // Record exactly which commit is being built
        sh 'git log --oneline -1'
      }
    }

    stage('Install dependencies') {
      // Run this stage inside the Node.js 24 image matching campus-notes' "engines" field
      agent {
        docker {
          image 'node:24-slim'
          // Reuse the workspace checked out above instead of creating a new one
          reuseNode true
        }
      }
      environment {
        // Keep the npm cache inside the workspace (the container user has no home directory)
        npm_config_cache = "${WORKSPACE}/.npm"
      }
      steps {
        // Show the toolchain versions in the log
        sh 'node --version && npm --version'
        // Install exactly the versions recorded in package-lock.json
        sh 'npm ci --no-audit --no-fund'
        // Fail fast on broken source: syntax-check every JavaScript file in src/
        sh 'for f in src/*.js; do node --check "$f"; done'
      }
    }

    stage('Build image') {
      steps {
        // Build the campus-notes image from the Activity 11 Dockerfile
        sh 'docker build --pull -t "$IMAGE" .'
      }
    }

    stage('Provision isolated network') {
      steps {
        sh '''
          # --internal: no route off the host, in either direction
          docker network create --internal "$CI_NET"

          # Start campus-notes on that network ONLY; no -p flag, so no host port is published
          docker run -d --name "$APP" --network "$CI_NET" --network-alias campus-notes \
            -e SESSION_SECRET=ci-only-not-a-secret "$IMAGE"

          # Evidence 1: nothing is published on the Jenkins host (output must be empty)
          test -z "$(docker port "$APP")" && echo "OK: no published ports"

          # Evidence 2: the network is flagged internal
          docker network inspect -f 'Internal={{.Internal}}' "$CI_NET"

          # Evidence 3: a container on the network cannot reach the internet
          if docker run --rm --network "$CI_NET" curlimages/curl:8.10.1 -sS -m 5 -o /dev/null https://github.com; then
            echo "ERROR: $CI_NET has outbound access"; exit 1
          fi
          echo "OK: no outbound access from $CI_NET"
        '''
      }
    }

    stage('Smoke test') {
      steps {
        sh '''
          # Call /health from a throw-away curl container on the same private network
          docker run --rm --network "$CI_NET" curlimages/curl:8.10.1 \
            -fsS --retry 20 --retry-delay 1 --retry-all-errors http://campus-notes:3000/health
        '''
      }
    }
  }

  post {
    always {
      // Tear down the private environment whether the build passed or failed
      sh '''
        docker rm -f "$APP" >/dev/null 2>&1 || true
        docker network rm "$CI_NET" >/dev/null 2>&1 || true
        docker image rm "$IMAGE" >/dev/null 2>&1 || true
      '''
    }
    failure {
      // Reminder printed at the end of a red build
      echo 'Pipeline failed. Read which stage failed before changing anything.'
    }
  }
}
