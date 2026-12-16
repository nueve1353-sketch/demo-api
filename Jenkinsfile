pipeline {
  agent any

  environment {
    REGISTRY   = 'docker.io'
    IMAGE_NAME = 'brandon19028/demo-api'
    // IMAGE_TAG (<build>-<commit>) est défini dans le stage Checkout :
    // le hash du commit n'est connu qu'après la récupération du code.
  }

  options {
    timeout(time: 30, unit: 'MINUTES')
    buildDiscarder(logRotator(numToKeepStr: '15'))
    disableConcurrentBuilds()
    skipDefaultCheckout(true)
  }

  stages {
    stage('Checkout') {
      steps {
        script {
          def scmVars = checkout scm
          env.IMAGE_TAG = "${env.BUILD_NUMBER}-${scmVars.GIT_COMMIT.take(7)}"
        }
        echo "Image : ${IMAGE_NAME}:${IMAGE_TAG}"
      }
    }

    stage('Install & Lint') {
      agent {
        docker {
          image 'node:22-alpine'
          reuseNode true
        }
      }
      steps {
        sh 'npm ci'
        sh 'npm run lint'
      }
    }

    stage('Tests') {
      agent {
        docker {
          image 'node:22-alpine'
          reuseNode true
        }
      }
      steps {
        sh 'JEST_JUNIT_OUTPUT_DIR=reports npm test -- --reporters=default --reporters=jest-junit'
      }
      post {
        always { junit 'reports/*.xml' }
      }
    }

    stage('Build image') {
      steps {
        sh 'docker build -t "$IMAGE_NAME:$IMAGE_TAG" .'
      }
    }

    stage('Scan sécurité') {
      steps {
        sh '''
          docker run --rm \
            -v /var/run/docker.sock:/var/run/docker.sock \
            -v trivy-cache:/root/.cache/ \
            aquasec/trivy:0.69.3 image \
              --severity CRITICAL --exit-code 1 --no-progress \
              "$IMAGE_NAME:$IMAGE_TAG"
        '''
      }
    }

    stage('Push') {
      when { branch 'main' }
      steps {
        withCredentials([usernamePassword(credentialsId: 'dockerhub-creds',
                                          usernameVariable: 'DOCKER_USER',
                                          passwordVariable: 'DOCKER_PASS')]) {
          sh 'echo "$DOCKER_PASS" | docker login "$REGISTRY" -u "$DOCKER_USER" --password-stdin'
        }
        sh '''
          docker push "$IMAGE_NAME:$IMAGE_TAG"
          docker tag "$IMAGE_NAME:$IMAGE_TAG" "$IMAGE_NAME:latest"
          docker push "$IMAGE_NAME:latest"
        '''
      }
    }

    stage('Déploiement recette') {
      when { branch 'main' }
      steps {
        sh '''
          docker rm -f demo-api-recette || true
          docker run -d --name demo-api-recette -p 3001:3000 \
            -e APP_VERSION="$IMAGE_TAG" "$IMAGE_NAME:$IMAGE_TAG"
        '''
      }
    }

    stage('Smoke test') {
      when { branch 'main' }
      steps {
        sh '''
          for i in 1 2 3 4 5; do
            if docker exec demo-api-recette wget -qO- http://localhost:3000/health; then
              echo " -> recette OK"; exit 0
            fi
            echo "Essai $i/5 échoué, nouvel essai dans 3 s"; sleep 3
          done
          exit 1
        '''
      }
    }

    stage('Validation production') {
      when { branch 'main' }
      input {
        message 'Déployer cette version en production ?'
        ok 'Valider'
      }
      steps {
        echo "Déploiement production simulé de ${IMAGE_NAME}:${IMAGE_TAG}"
      }
    }
  }

  post {
    always {
      sh 'docker logout "$REGISTRY" || true'
      cleanWs()
    }
    success { echo "SUCCÈS : ${IMAGE_NAME}:${IMAGE_TAG} testée, publiée et déployée en recette." }
    failure { echo "ÉCHEC du build #${BUILD_NUMBER} : consultez le stage en rouge et les logs." }
  }
}
