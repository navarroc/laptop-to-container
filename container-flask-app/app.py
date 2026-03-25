import os
import subprocess
import threading
from flask import Flask, jsonify, render_template, request

app = Flask(__name__)

script_running = False

@app.route('/', methods=['GET', 'POST'])
def index():
    global script_running

    selected_source = None
    selected_folder = None
    selected_envfile = None
    selected_python = None
    selected_imgtag = None
    selected_mainclass = None
    selected_arch = None
    selected_registry = None
    build_type = "pip"

    if request.method == "POST":
        # -s
        selected_source = request.form.get("source")
        # -e
        selected_envfile = request.form.get("envfile")
        # -d
        selected_imgtag = request.form.get("imgtag")
        # -m
        selected_mainclass = request.form.get("mainclass")
        # -p
        selected_arch = request.form.get("arch")
        # -r
        selected_registry = request.form.get("registry")
        # -a
        selected_folder = request.form.get("folder")
        # -f
        selected_python = request.form.get("minpython")

        args = {}

        if selected_source is not None:
            args['s'] = selected_source
        if selected_folder is not None:
            args['a'] = selected_folder
        if selected_envfile is not None:
            args['e'] = selected_envfile
            if selected_envfile.endswith((".yml", ".yaml")):
                build_type = "conda"
            elif selected_envfile.endswith(".lock"):
                build_type = "rproj"
        if selected_imgtag is not None:
            args['d'] = selected_imgtag
        if selected_mainclass is not None:
            args['m'] = selected_mainclass
        if selected_arch is not None:
            args['p'] = selected_arch
        if selected_registry is not None and selected_registry != "":
            args['r'] = selected_registry
        if selected_python is not None and selected_python != "":
            args['f'] = selected_python

        thread = threading.Thread(target=run_bash_script, args=(args, build_type))
        thread.start()


    architectures = ["linux/amd64", "linux/arm64"]


    return render_template("index.html", architectures=architectures, selected_arch=selected_arch,
                           selected_mainclass=selected_mainclass, selected_imgtag=selected_imgtag,
                           selected_envfile=selected_envfile, selected_python=selected_python,
                           selected_source=selected_source, selected_registry=selected_registry,
                           selected_folder=selected_folder)

def run_bash_script(args, build_type):
    global script_running
    script_running = True
    print("Run bash script, build type is " + build_type)
    command = ["bash"]
    if build_type == "pip":
        command.append('../create_docker_pip.sh')
    elif build_type == "conda":
        command.append('../create_docker.sh')
    elif build_type == "rproj":
        command.append('../create_docker_r.sh')

    for flag, value in args.items():
        if len(flag) == 1:
            command.append(f'-{flag}')
        else:
            command.append(f'--{flag}')
        command.append(str(value))

    print("command to run: ")
    print(command)

    try:
        # Execute the Bash script and capture its output
        #result = subprocess.run(command, capture_output=True, text=True, check=True)
        process = subprocess.Popen(command, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, preexec_fn=os.setsid)
        print("ran the script, get the output")
        # stdout = result.stdout
        # stderr = result.stderr
        # print(stdout)
        # return f"Script output:\nSTDOUT: {stdout}\nSTDERR: {stderr}"
        # return {"message": f"Script '{command}' started in the background."}
        process.wait()
    # except subprocess.CalledProcessError as e:
    #     return f"Error executing Bash script (exit code {e.returncode}):\nSTDOUT: {e.stdout}\nSTDERR: {e.stderr}"
    except Exception as e:
        return f"An unexpected error occurred: {e}"
    finally:
        script_running = False

@app.route("/script-status")
def script_status():
    global script_running
    return jsonify({"running": script_running})

@app.route("/healthz")
def healthz():
    health_status = {"status": "healthy"}
    return jsonify(health_status), 200

if __name__ == '__main__':
    app.run(host="0.0.0.0", port=5000, debug=True)