import subprocess
from flask import Flask, jsonify, render_template, request

app = Flask(__name__)


@app.route('/', methods=['GET', 'POST'])
def index():
    selected_source = None
    selected_envfile = None
    selected_imgtag = None
    selected_mainclass = None
    selected_arch = None

    if request.method == "POST":
        print("post")
        print(request.form.get("arch"))
        selected_source = request.form.get("source")
        selected_envfile = request.form.get("envfile")
        selected_imgtag = request.form.get("imgtag")
        selected_mainclass = request.form.get("mainclass")
        selected_arch = request.form.get("arch")

        run_bash_script()

    architectures = ["amd64", "arm64"]



    return render_template("index.html", architectures=architectures, selected_arch=selected_arch,
                           selected_mainclass=selected_mainclass, selected_imgtag=selected_imgtag,
                           selected_envfile=selected_envfile, selected_source=selected_source)

def run_bash_script():
    print("Run bash script")
    script_path = '/home/cnavarro/git/l2c/hello_world.sh'
    try:


        command = [script_path]
        # Execute the Bash script and capture its output
        result = subprocess.run(['bash', script_path], capture_output=True, text=True, check=True)
        print("ran the script, get the output")
        stdout = result.stdout
        stderr = result.stderr
        print(stdout)
        return f"Script output:\nSTDOUT: {stdout}\nSTDERR: {stderr}"
    except subprocess.CalledProcessError as e:
        return f"Error executing Bash script (exit code {e.returncode}):\nSTDOUT: {e.stdout}\nSTDERR: {e.stderr}"
    except Exception as e:
        return f"An unexpected error occurred: {e}"

@app.route("/healthz")
def healthz():
    health_status = {"status": "healthy"}
    return jsonify(health_status), 200

if __name__ == '__main__':
    app.run(debug=True)